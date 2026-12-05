from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Optional
import uuid

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.exceptions import AppException
from app.models.booking import Booking, BookingItem, BookingStatus
from app.models.payment import Payment, PaymentMode
from app.schemas.booking import (
    BookingCreateRequest,
    BookingItemResponse,
    BookingItemsUpdateRequest,
    BookingPaymentCreateRequest,
    BookingResponse,
    BookingReturnRequest,
    DashboardSummaryResponse,
    PaymentResponse,
)
from app.services.availability import lock_and_validate_stock


def _rental_days(start_date: date, end_date: date) -> int:
    return (end_date - start_date).days + 1


def to_booking_response(booking: Booking) -> BookingResponse:
    days_count = _rental_days(booking.start_date, booking.end_date)
    item_responses = [
        BookingItemResponse(
            id=bi.id,
            booking_id=bi.booking_id,
            item_id=bi.item_id,
            item_name=bi.item.item_name if bi.item else "",
            item_name_hi=bi.item.item_name_hi if bi.item else None,
            booked_qty=bi.booked_qty,
            returned_qty=bi.returned_qty,
            damaged_qty=bi.damaged_qty,
            rate_applied=bi.rate_applied,
            damage_charge_applied=bi.damage_charge_applied,
        )
        for bi in booking.items
    ]
    payment_responses = [PaymentResponse.model_validate(p) for p in booking.payments]
    return BookingResponse(
        id=booking.id,
        vendor_id=booking.vendor_id,
        customer_name=booking.customer_name,
        customer_phone=booking.customer_phone,
        event_address=booking.event_address,
        start_date=booking.start_date,
        end_date=booking.end_date,
        days_count=days_count,
        total_amount=booking.total_amount,
        damage_charges=booking.damage_charges,
        advance_paid=booking.advance_paid,
        balance_amount=booking.balance_amount,
        status=booking.status,
        notes=booking.notes,
        created_at=booking.created_at,
        updated_at=booking.updated_at,
        items=item_responses,
        payments=payment_responses,
    )


async def _get_vendor_booking_or_404(
    db: AsyncSession, vendor_id: uuid.UUID, booking_id: uuid.UUID
) -> Booking:
    stmt = (
        select(Booking)
        .options(
            selectinload(Booking.items).selectinload(BookingItem.item),
            selectinload(Booking.payments),
        )
        .where(Booking.id == booking_id, Booking.vendor_id == vendor_id)
    )
    booking = (await db.execute(stmt)).scalar_one_or_none()
    if booking is None:
        raise AppException(
            status_code=404,
            error_code="BOOKING_NOT_FOUND",
            message="Booking not found.",
        )
    return booking


async def create_booking(
    db: AsyncSession, vendor_id: uuid.UUID, payload: BookingCreateRequest
) -> BookingResponse:
    requested_map = {line.item_id: line.booked_qty for line in payload.items}
    items_by_id = await lock_and_validate_stock(
        db=db,
        vendor_id=vendor_id,
        start_date=payload.start_date,
        end_date=payload.end_date,
        requested_quantities=requested_map,
    )

    days_count = Decimal(_rental_days(payload.start_date, payload.end_date))
    total_amount = Decimal("0.00")
    booking_items: list[BookingItem] = []

    for line in payload.items:
        inv = items_by_id[line.item_id]
        rate = line.rate_applied if line.rate_applied is not None else inv.default_rate_per_day
        line_total = (rate * Decimal(line.booked_qty) * days_count).quantize(Decimal("0.01"))
        total_amount += line_total
        booking_items.append(
            BookingItem(
                item_id=inv.id,
                booked_qty=line.booked_qty,
                returned_qty=0,
                damaged_qty=0,
                rate_applied=rate,
                damage_charge_applied=inv.damage_charge_per_unit,
            )
        )

    advance_paid = payload.advance_paid.quantize(Decimal("0.01"))
    if advance_paid > total_amount:
        raise AppException(
            status_code=400,
            error_code="ADVANCE_EXCEEDS_TOTAL",
            message="Advance paid cannot exceed total booking amount.",
        )

    balance_amount = (total_amount - advance_paid).quantize(Decimal("0.01"))
    booking = Booking(
        vendor_id=vendor_id,
        customer_name=payload.customer_name.strip(),
        customer_phone=payload.customer_phone,
        event_address=payload.event_address.strip(),
        start_date=payload.start_date,
        end_date=payload.end_date,
        total_amount=total_amount,
        damage_charges=Decimal("0.00"),
        advance_paid=advance_paid,
        balance_amount=balance_amount,
        status=BookingStatus.BOOKED,
        notes=payload.notes,
        items=booking_items,
    )
    db.add(booking)
    await db.flush()

    if advance_paid > Decimal("0.00"):
        db.add(
            Payment(
                booking_id=booking.id,
                amount=advance_paid,
                payment_mode=payload.payment_mode,
                payment_date=datetime.now(timezone.utc),
                notes="Advance payment at booking",
            )
        )

    await db.commit()
    created = await _get_vendor_booking_or_404(db, vendor_id, booking.id)
    return to_booking_response(created)


async def update_booking_items(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    booking_id: uuid.UUID,
    payload: BookingItemsUpdateRequest,
) -> BookingResponse:
    """Update or add items on an existing active booking with double-booking stock validation."""
    booking = await _get_vendor_booking_or_404(db, vendor_id, booking_id)
    if booking.status not in (BookingStatus.BOOKED, BookingStatus.DISPATCHED):
        raise AppException(
            status_code=400,
            error_code="INVALID_STATUS_TRANSITION",
            message=f"Cannot edit items for booking in '{booking.status.value}' status.",
        )

    requested_map = {line.item_id: line.booked_qty for line in payload.items}
    items_by_id = await lock_and_validate_stock(
        db=db,
        vendor_id=vendor_id,
        start_date=booking.start_date,
        end_date=booking.end_date,
        requested_quantities=requested_map,
        exclude_booking_id=booking.id,
    )

    existing_by_item_id = {bi.item_id: bi for bi in booking.items}
    incoming_item_ids = set(requested_map.keys())

    # Remove items omitted from the updated list (only if none returned/damaged yet)
    for existing_bi in list(booking.items):
        if existing_bi.item_id not in incoming_item_ids:
            if existing_bi.returned_qty > 0 or existing_bi.damaged_qty > 0:
                raise AppException(
                    status_code=400,
                    error_code="ITEM_ALREADY_ACCOUNTED",
                    message="Cannot remove an item that already has returned or damaged quantities.",
                )
            booking.items.remove(existing_bi)

    days_count = Decimal(_rental_days(booking.start_date, booking.end_date))
    total_amount = Decimal("0.00")

    for line in payload.items:
        inv = items_by_id[line.item_id]
        existing_bi = existing_by_item_id.get(line.item_id)
        if existing_bi is not None:
            if line.booked_qty < (existing_bi.returned_qty + existing_bi.damaged_qty):
                raise AppException(
                    status_code=400,
                    error_code="INVALID_QUANTITY",
                    message=f"Booked quantity for {inv.item_name} cannot be less than returned + damaged.",
                )
            rate = line.rate_applied if line.rate_applied is not None else existing_bi.rate_applied
            existing_bi.booked_qty = line.booked_qty
            existing_bi.rate_applied = rate
        else:
            rate = line.rate_applied if line.rate_applied is not None else inv.default_rate_per_day
            booking.items.append(
                BookingItem(
                    item_id=inv.id,
                    booked_qty=line.booked_qty,
                    returned_qty=0,
                    damaged_qty=0,
                    rate_applied=rate,
                    damage_charge_applied=inv.damage_charge_per_unit,
                )
            )
        total_amount += (rate * Decimal(line.booked_qty) * days_count).quantize(Decimal("0.01"))

    if payload.notes is not None:
        booking.notes = payload.notes

    paid_sum = (
        await db.execute(
            select(func.coalesce(func.sum(Payment.amount), 0)).where(Payment.booking_id == booking.id)
        )
    ).scalar_one()
    total_paid = Decimal(paid_sum).quantize(Decimal("0.01"))

    booking.total_amount = total_amount.quantize(Decimal("0.01"))
    grand_total = (booking.total_amount + booking.damage_charges).quantize(Decimal("0.01"))
    booking.balance_amount = max(Decimal("0.00"), grand_total - total_paid)

    await db.commit()
    updated = await _get_vendor_booking_or_404(db, vendor_id, booking.id)
    return to_booking_response(updated)


async def list_bookings(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    status_filter: Optional[BookingStatus] = None,
    customer_phone: Optional[str] = None,
    event_date: Optional[date] = None,
) -> list[BookingResponse]:
    stmt = (
        select(Booking)
        .options(
            selectinload(Booking.items).selectinload(BookingItem.item),
            selectinload(Booking.payments),
        )
        .where(Booking.vendor_id == vendor_id)
        .order_by(Booking.start_date.asc(), Booking.created_at.desc())
    )
    if status_filter is not None:
        stmt = stmt.where(Booking.status == status_filter)
    if customer_phone:
        stmt = stmt.where(Booking.customer_phone.contains(customer_phone.strip()))
    if event_date is not None:
        stmt = stmt.where(Booking.start_date <= event_date, Booking.end_date >= event_date)

    bookings = (await db.execute(stmt)).scalars().all()
    return [to_booking_response(b) for b in bookings]


async def dispatch_booking(
    db: AsyncSession, vendor_id: uuid.UUID, booking_id: uuid.UUID
) -> BookingResponse:
    booking = await _get_vendor_booking_or_404(db, vendor_id, booking_id)
    if booking.status != BookingStatus.BOOKED:
        raise AppException(
            status_code=400,
            error_code="INVALID_STATUS_TRANSITION",
            message=f"Only 'booked' orders can be dispatched (current status: '{booking.status.value}').",
        )
    booking.status = BookingStatus.DISPATCHED
    await db.commit()
    updated = await _get_vendor_booking_or_404(db, vendor_id, booking.id)
    return to_booking_response(updated)


async def return_booking(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    booking_id: uuid.UUID,
    payload: BookingReturnRequest,
) -> BookingResponse:
    booking = await _get_vendor_booking_or_404(db, vendor_id, booking_id)
    if booking.status not in (BookingStatus.BOOKED, BookingStatus.DISPATCHED):
        raise AppException(
            status_code=400,
            error_code="INVALID_STATUS_TRANSITION",
            message=f"Cannot record return for booking in '{booking.status.value}' status.",
        )

    items_by_bi_id = {bi.id: bi for bi in booking.items}
    total_damage_charges = Decimal("0.00")

    for entry in payload.items:
        bi = items_by_bi_id.get(entry.booking_item_id)
        if bi is None:
            raise AppException(
                status_code=404,
                error_code="BOOKING_ITEM_NOT_FOUND",
                message=f"Booking item {entry.booking_item_id} does not belong to this booking.",
            )
        if entry.returned_qty + entry.damaged_qty > bi.booked_qty:
            raise AppException(
                status_code=400,
                error_code="INVALID_RETURN_QUANTITY",
                message=(
                    f"Returned ({entry.returned_qty}) + damaged ({entry.damaged_qty}) exceeds "
                    f"booked quantity ({bi.booked_qty}) for {bi.item.item_name}."
                ),
            )
        bi.returned_qty = entry.returned_qty
        bi.damaged_qty = entry.damaged_qty

    for bi in booking.items:
        # Missing items are also treated as unreturned/damaged if caller accounted for them via damaged_qty
        unit_damage = bi.damage_charge_applied or (
            bi.item.damage_charge_per_unit if bi.item else Decimal("0.00")
        )
        total_damage_charges += (Decimal(bi.damaged_qty) * unit_damage).quantize(Decimal("0.01"))

    booking.damage_charges = total_damage_charges.quantize(Decimal("0.01"))

    if payload.extra_payment_amount > Decimal("0.00"):
        db.add(
            Payment(
                booking_id=booking.id,
                amount=payload.extra_payment_amount.quantize(Decimal("0.01")),
                payment_mode=payload.payment_mode,
                payment_date=datetime.now(timezone.utc),
                notes=payload.notes or "Payment at return",
            )
        )
        await db.flush()

    paid_sum = (
        await db.execute(
            select(func.coalesce(func.sum(Payment.amount), 0)).where(Payment.booking_id == booking.id)
        )
    ).scalar_one()

    total_paid = Decimal(paid_sum).quantize(Decimal("0.01"))
    grand_total = (booking.total_amount + booking.damage_charges).quantize(Decimal("0.01"))
    booking.balance_amount = max(Decimal("0.00"), grand_total - total_paid)
    booking.status = (
        BookingStatus.COMPLETED if booking.balance_amount == Decimal("0.00") else BookingStatus.RETURNED
    )

    await db.commit()
    updated = await _get_vendor_booking_or_404(db, vendor_id, booking.id)
    return to_booking_response(updated)


async def add_booking_payment(
    db: AsyncSession,
    vendor_id: uuid.UUID,
    booking_id: uuid.UUID,
    payload: BookingPaymentCreateRequest,
) -> BookingResponse:
    booking = await _get_vendor_booking_or_404(db, vendor_id, booking_id)
    if booking.status == BookingStatus.CANCELLED:
        raise AppException(
            status_code=400,
            error_code="BOOKING_CANCELLED",
            message="Cannot record payment for a cancelled booking.",
        )

    payment_amount = payload.amount.quantize(Decimal("0.01"))
    if payment_amount > booking.balance_amount:
        raise AppException(
            status_code=400,
            error_code="PAYMENT_EXCEEDS_BALANCE",
            message=f"Payment (₹{payment_amount}) exceeds remaining balance (₹{booking.balance_amount}).",
        )

    db.add(
        Payment(
            booking_id=booking.id,
            amount=payment_amount,
            payment_mode=payload.payment_mode,
            payment_date=datetime.now(timezone.utc),
            notes=payload.notes,
        )
    )
    booking.balance_amount = (booking.balance_amount - payment_amount).quantize(Decimal("0.01"))
    if booking.status == BookingStatus.RETURNED and booking.balance_amount == Decimal("0.00"):
        booking.status = BookingStatus.COMPLETED

    await db.commit()
    updated = await _get_vendor_booking_or_404(db, vendor_id, booking.id)
    return to_booking_response(updated)


async def get_dashboard_summary(
    db: AsyncSession, vendor_id: uuid.UUID, target_date: Optional[date] = None
) -> DashboardSummaryResponse:
    today = target_date or date.today()

    dispatches_stmt = (
        select(Booking)
        .options(
            selectinload(Booking.items).selectinload(BookingItem.item),
            selectinload(Booking.payments),
        )
        .where(
            Booking.vendor_id == vendor_id,
            Booking.start_date == today,
            Booking.status.in_([BookingStatus.BOOKED, BookingStatus.DISPATCHED]),
        )
        .order_by(Booking.created_at.asc())
    )
    returns_stmt = (
        select(Booking)
        .options(
            selectinload(Booking.items).selectinload(BookingItem.item),
            selectinload(Booking.payments),
        )
        .where(
            Booking.vendor_id == vendor_id,
            Booking.end_date == today,
            Booking.status.in_([BookingStatus.BOOKED, BookingStatus.DISPATCHED]),
        )
        .order_by(Booking.created_at.asc())
    )

    active_count_stmt = select(func.count(Booking.id)).where(
        Booking.vendor_id == vendor_id,
        Booking.status.in_([BookingStatus.BOOKED, BookingStatus.DISPATCHED]),
    )
    pending_balance_stmt = select(func.coalesce(func.sum(Booking.balance_amount), 0)).where(
        Booking.vendor_id == vendor_id,
        Booking.status != BookingStatus.CANCELLED,
        Booking.balance_amount > 0,
    )

    today_dispatches = (await db.execute(dispatches_stmt)).scalars().all()
    today_returns = (await db.execute(returns_stmt)).scalars().all()
    active_count = (await db.execute(active_count_stmt)).scalar_one()
    pending_balance = (await db.execute(pending_balance_stmt)).scalar_one()

    return DashboardSummaryResponse(
        today_dispatches_count=len(today_dispatches),
        today_returns_count=len(today_returns),
        active_bookings_count=int(active_count or 0),
        pending_balance_total=Decimal(pending_balance or 0).quantize(Decimal("0.01")),
        today_dispatches=[to_booking_response(b) for b in today_dispatches],
        today_returns=[to_booking_response(b) for b in today_returns],
    )
