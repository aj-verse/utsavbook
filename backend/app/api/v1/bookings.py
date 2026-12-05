from datetime import date
from typing import Optional
import uuid

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_vendor, require_active_subscription
from app.core.exceptions import AppException
from app.models.booking import BookingStatus
from app.models.vendor import Vendor
from app.schemas.booking import (
    BookingCreateRequest,
    BookingItemsUpdateRequest,
    BookingPaymentCreateRequest,
    BookingResponse,
    BookingReturnRequest,
)
from app.services.booking_service import (
    _get_vendor_booking_or_404,
    add_booking_payment,
    create_booking,
    dispatch_booking,
    list_bookings,
    return_booking,
    to_booking_response,
    update_booking_items,
)

router = APIRouter(prefix="/bookings", tags=["Bookings"])


@router.post("", response_model=BookingResponse, status_code=status.HTTP_201_CREATED)
async def create_new_booking(
    payload: BookingCreateRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    return await create_booking(db, vendor.id, payload)


@router.get("", response_model=list[BookingResponse])
async def get_bookings(
    status_filter: Optional[BookingStatus] = Query(default=None, alias="status"),
    customer_phone: Optional[str] = Query(default=None),
    event_date: Optional[date] = Query(default=None, alias="date"),
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> list[BookingResponse]:
    return await list_bookings(
        db=db,
        vendor_id=vendor.id,
        status_filter=status_filter,
        customer_phone=customer_phone,
        event_date=event_date,
    )


@router.get("/{booking_id}", response_model=BookingResponse)
async def get_booking_detail(
    booking_id: uuid.UUID,
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    booking = await _get_vendor_booking_or_404(db, vendor.id, booking_id)
    return to_booking_response(booking)


@router.put("/{booking_id}/items", response_model=BookingResponse)
async def edit_booking_items(
    booking_id: uuid.UUID,
    payload: BookingItemsUpdateRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    return await update_booking_items(db, vendor.id, booking_id, payload)


@router.post("/{booking_id}/dispatch", response_model=BookingResponse)
async def mark_booking_dispatched(
    booking_id: uuid.UUID,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    return await dispatch_booking(db, vendor.id, booking_id)


@router.post("/{booking_id}/return", response_model=BookingResponse)
async def mark_booking_returned(
    booking_id: uuid.UUID,
    payload: BookingReturnRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    return await return_booking(db, vendor.id, booking_id, payload)


@router.post("/{booking_id}/cancel", response_model=BookingResponse)
async def cancel_booking(
    booking_id: uuid.UUID,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    booking = await _get_vendor_booking_or_404(db, vendor.id, booking_id)
    if booking.status != BookingStatus.BOOKED:
        raise AppException(
            status_code=400,
            error_code="INVALID_STATUS_TRANSITION",
            message="Only un-dispatched bookings in 'booked' status can be cancelled.",
        )
    booking.status = BookingStatus.CANCELLED
    await db.commit()
    updated = await _get_vendor_booking_or_404(db, vendor.id, booking_id)
    return to_booking_response(updated)


@router.post("/{booking_id}/payments", response_model=BookingResponse)
async def record_booking_payment(
    booking_id: uuid.UUID,
    payload: BookingPaymentCreateRequest,
    vendor: Vendor = Depends(require_active_subscription),
    db: AsyncSession = Depends(get_db),
) -> BookingResponse:
    return await add_booking_payment(db, vendor.id, booking_id, payload)
