from datetime import date
from typing import Optional
import uuid

from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.exceptions import AppException, InsufficientStockException
from app.models.booking import Booking, BookingItem, BookingStatus
from app.models.inventory import InventoryCategory, InventoryItem
from app.schemas.inventory import InventoryAvailabilityItem

ACTIVE_STOCK_HOLDING_STATUSES = (BookingStatus.BOOKED, BookingStatus.DISPATCHED)


def _overlapping_booked_subquery(
    vendor_id: uuid.UUID,
    start_date: date,
    end_date: date,
    exclude_booking_id: Optional[uuid.UUID] = None,
) -> Select:
    """Build subquery computing total booked quantity per item for overlapping active bookings."""
    stmt = (
        select(
            BookingItem.item_id.label("item_id"),
            func.coalesce(func.sum(BookingItem.booked_qty), 0).label("booked_qty"),
        )
        .join(Booking, Booking.id == BookingItem.booking_id)
        .where(
            Booking.vendor_id == vendor_id,
            Booking.status.in_(ACTIVE_STOCK_HOLDING_STATUSES),
            Booking.start_date <= end_date,
            Booking.end_date >= start_date,
        )
    )
    if exclude_booking_id is not None:
        stmt = stmt.where(Booking.id != exclude_booking_id)
    return stmt.group_by(BookingItem.item_id)


async def get_inventory_availability(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    start_date: date,
    end_date: date,
    category: Optional[InventoryCategory] = None,
) -> list[InventoryAvailabilityItem]:
    """
    Calculate real-time available stock for all active items of a vendor across [start_date, end_date].
    Available stock = total_quantity - sum(booked_qty in overlapping BOOKED/DISPATCHED bookings).
    """
    if end_date < start_date:
        raise AppException(
            status_code=400,
            error_code="INVALID_DATE_RANGE",
            message="end_date must be on or after start_date.",
        )

    booked_subq = _overlapping_booked_subquery(vendor_id, start_date, end_date).subquery()

    query = (
        select(
            InventoryItem,
            func.coalesce(booked_subq.c.booked_qty, 0).label("booked_qty"),
        )
        .outerjoin(booked_subq, InventoryItem.id == booked_subq.c.item_id)
        .where(
            InventoryItem.vendor_id == vendor_id,
            InventoryItem.is_active.is_(True),
        )
        .order_by(InventoryItem.category, InventoryItem.item_name)
    )
    if category is not None:
        query = query.where(InventoryItem.category == category)

    rows = (await db.execute(query)).all()
    results: list[InventoryAvailabilityItem] = []
    for item, booked_qty in rows:
        booked_int = int(booked_qty or 0)
        available_int = max(0, item.total_quantity - booked_int)
        results.append(
            InventoryAvailabilityItem(
                item_id=item.id,
                item_name=item.item_name,
                item_name_hi=item.item_name_hi,
                category=item.category,
                total_quantity=item.total_quantity,
                booked_quantity=booked_int,
                available_quantity=available_int,
                default_rate_per_day=item.default_rate_per_day,
                damage_charge_per_unit=item.damage_charge_per_unit,
            )
        )
    return results


async def lock_and_validate_stock(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    start_date: date,
    end_date: date,
    requested_quantities: dict[uuid.UUID, int],
    exclude_booking_id: Optional[uuid.UUID] = None,
) -> dict[uuid.UUID, InventoryItem]:
    """
    Atomically lock requested InventoryItem rows (FOR UPDATE on PostgreSQL) in deterministic
    UUID order to prevent race conditions and double-booking, then verify stock availability.
    """
    if not requested_quantities:
        raise AppException(
            status_code=400,
            error_code="EMPTY_BOOKING_ITEMS",
            message="At least one inventory item is required for a booking.",
        )

    ordered_ids = sorted(requested_quantities.keys(), key=str)

    item_stmt = (
        select(InventoryItem)
        .where(
            InventoryItem.vendor_id == vendor_id,
            InventoryItem.id.in_(ordered_ids),
            InventoryItem.is_active.is_(True),
        )
        .order_by(InventoryItem.id)
    )

    dialect_name = db.bind.dialect.name if db.bind is not None else ""
    if dialect_name == "postgresql":
        item_stmt = item_stmt.with_for_update()

    locked_items = (await db.execute(item_stmt)).scalars().all()
    items_by_id: dict[uuid.UUID, InventoryItem] = {item.id: item for item in locked_items}

    missing_ids = [str(item_id) for item_id in ordered_ids if item_id not in items_by_id]
    if missing_ids:
        raise AppException(
            status_code=404,
            error_code="INVENTORY_ITEM_NOT_FOUND",
            message="One or more inventory items were not found for this vendor.",
            details={"missing_item_ids": missing_ids},
        )

    booked_subq = _overlapping_booked_subquery(
        vendor_id=vendor_id,
        start_date=start_date,
        end_date=end_date,
        exclude_booking_id=exclude_booking_id,
    )
    booked_rows = (
        await db.execute(
            booked_subq.where(BookingItem.item_id.in_(ordered_ids))
        )
    ).all()
    booked_map: dict[uuid.UUID, int] = {row.item_id: int(row.booked_qty or 0) for row in booked_rows}

    shortages: list[dict[str, object]] = []
    for item_id in ordered_ids:
        item = items_by_id[item_id]
        requested_qty = requested_quantities[item_id]
        already_booked = booked_map.get(item_id, 0)
        available_qty = max(0, item.total_quantity - already_booked)
        if requested_qty > available_qty:
            shortages.append(
                {
                    "item_id": str(item_id),
                    "item_name": item.item_name,
                    "requested_qty": requested_qty,
                    "available_qty": available_qty,
                    "booked_qty": already_booked,
                    "total_quantity": item.total_quantity,
                }
            )

    if shortages:
        summary = ", ".join(
            f"{s['item_name']} (requested {s['requested_qty']}, available {s['available_qty']})"
            for s in shortages
        )
        raise InsufficientStockException(
            message=f"Insufficient stock for selected dates ({start_date} to {end_date}): {summary}",
            shortages=shortages,
        )

    return items_by_id
