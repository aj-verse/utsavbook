from datetime import date
from typing import Optional
import uuid

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_vendor, require_active_subscription
from app.core.exceptions import AppException
from app.models.inventory import InventoryCategory, InventoryItem
from app.models.vendor import Vendor
from app.schemas.inventory import (
    InventoryAvailabilityResponse,
    InventoryCreateRequest,
    InventoryItemResponse,
    InventoryUpdateRequest,
)
from app.services.availability import get_inventory_availability

router = APIRouter(prefix="/inventory", tags=["Inventory"])


@router.get("", response_model=list[InventoryItemResponse])
async def list_inventory(
    category: Optional[InventoryCategory] = Query(default=None),
    include_inactive: bool = Query(default=False),
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> list[InventoryItemResponse]:
    stmt = (
        select(InventoryItem)
        .where(InventoryItem.vendor_id == vendor.id)
        .order_by(InventoryItem.category, InventoryItem.item_name)
    )
    if not include_inactive:
        stmt = stmt.where(InventoryItem.is_active.is_(True))
    if category is not None:
        stmt = stmt.where(InventoryItem.category == category)

    items = (await db.execute(stmt)).scalars().all()
    return [InventoryItemResponse.model_validate(item) for item in items]


@router.get("/availability", response_model=InventoryAvailabilityResponse)
async def check_availability(
    start_date: date = Query(...),
    end_date: date = Query(...),
    category: Optional[InventoryCategory] = Query(default=None),
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> InventoryAvailabilityResponse:
    items = await get_inventory_availability(
        db=db,
        vendor_id=vendor.id,
        start_date=start_date,
        end_date=end_date,
        category=category,
    )
    return InventoryAvailabilityResponse(
        start_date=start_date,
        end_date=end_date,
        items=items,
    )


@router.post("", response_model=InventoryItemResponse, status_code=status.HTTP_201_CREATED)
async def create_inventory_item(
    payload: InventoryCreateRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> InventoryItemResponse:
    item = InventoryItem(
        vendor_id=vendor.id,
        item_name=payload.item_name.strip(),
        item_name_hi=payload.item_name_hi.strip() if payload.item_name_hi else None,
        category=payload.category,
        total_quantity=payload.total_quantity,
        default_rate_per_day=payload.default_rate_per_day,
        damage_charge_per_unit=payload.damage_charge_per_unit,
        is_active=True,
    )
    db.add(item)
    await db.commit()
    await db.refresh(item)
    return InventoryItemResponse.model_validate(item)


@router.put("/{item_id}", response_model=InventoryItemResponse)
async def update_inventory_item(
    item_id: uuid.UUID,
    payload: InventoryUpdateRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> InventoryItemResponse:
    item = (
        await db.execute(
            select(InventoryItem).where(
                InventoryItem.id == item_id,
                InventoryItem.vendor_id == vendor.id,
            )
        )
    ).scalar_one_or_none()
    if item is None:
        raise AppException(
            status_code=404,
            error_code="INVENTORY_ITEM_NOT_FOUND",
            message="Inventory item not found.",
        )

    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(item, field, value)

    await db.commit()
    await db.refresh(item)
    return InventoryItemResponse.model_validate(item)


@router.delete("/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_inventory_item(
    item_id: uuid.UUID,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> None:
    item = (
        await db.execute(
            select(InventoryItem).where(
                InventoryItem.id == item_id,
                InventoryItem.vendor_id == vendor.id,
            )
        )
    ).scalar_one_or_none()
    if item is None:
        raise AppException(
            status_code=404,
            error_code="INVENTORY_ITEM_NOT_FOUND",
            message="Inventory item not found.",
        )

    # Soft delete preserves historical booking item references
    item.is_active = False
    await db.commit()
