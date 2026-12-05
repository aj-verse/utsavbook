import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.models.booking import BookingStatus
from app.models.payment import PaymentMode
from app.schemas.auth import normalize_indian_phone


class BookingItemCreate(BaseModel):
    item_id: uuid.UUID
    booked_qty: int = Field(..., gt=0, le=1_000_000)
    rate_applied: Optional[Decimal] = Field(default=None, ge=0, max_digits=12, decimal_places=2)


class BookingItemsUpdateRequest(BaseModel):
    items: list[BookingItemCreate] = Field(..., min_length=1)
    notes: Optional[str] = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def validate_unique_items(self) -> "BookingItemsUpdateRequest":
        seen: set[uuid.UUID] = set()
        for line in self.items:
            if line.item_id in seen:
                raise ValueError(f"Duplicate item_id {line.item_id} in booking items.")
            seen.add(line.item_id)
        return self


class BookingCreateRequest(BaseModel):
    customer_name: str = Field(..., min_length=2, max_length=150)
    customer_phone: str = Field(..., min_length=10, max_length=15)
    event_address: str = Field(..., min_length=3, max_length=1000)
    start_date: date
    end_date: date
    advance_paid: Decimal = Field(default=Decimal("0.00"), ge=0, max_digits=12, decimal_places=2)
    payment_mode: PaymentMode = PaymentMode.CASH
    notes: Optional[str] = Field(default=None, max_length=1000)
    items: list[BookingItemCreate] = Field(..., min_length=1)

    @field_validator("customer_phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_indian_phone(v)

    @model_validator(mode="after")
    def validate_dates_and_unique_items(self) -> "BookingCreateRequest":
        if self.end_date < self.start_date:
            raise ValueError("end_date must be on or after start_date.")
        seen: set[uuid.UUID] = set()
        for line in self.items:
            if line.item_id in seen:
                raise ValueError(f"Duplicate item_id {line.item_id} in booking items.")
            seen.add(line.item_id)
        return self


class BookingReturnItemInput(BaseModel):
    booking_item_id: uuid.UUID
    returned_qty: int = Field(..., ge=0)
    damaged_qty: int = Field(..., ge=0)


class BookingReturnRequest(BaseModel):
    items: list[BookingReturnItemInput] = Field(..., min_length=1)
    extra_payment_amount: Decimal = Field(default=Decimal("0.00"), ge=0, max_digits=12, decimal_places=2)
    payment_mode: PaymentMode = PaymentMode.CASH
    notes: Optional[str] = Field(default=None, max_length=1000)


class BookingPaymentCreateRequest(BaseModel):
    amount: Decimal = Field(..., gt=0, max_digits=12, decimal_places=2)
    payment_mode: PaymentMode
    notes: Optional[str] = Field(default=None, max_length=500)


class PaymentResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    booking_id: uuid.UUID
    amount: Decimal
    payment_mode: PaymentMode
    payment_date: datetime
    notes: Optional[str] = None


class BookingItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    booking_id: uuid.UUID
    item_id: uuid.UUID
    item_name: str
    item_name_hi: Optional[str] = None
    booked_qty: int
    returned_qty: int
    damaged_qty: int
    rate_applied: Decimal
    damage_charge_applied: Decimal


class BookingResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    vendor_id: uuid.UUID
    customer_name: str
    customer_phone: str
    event_address: str
    start_date: date
    end_date: date
    days_count: int
    total_amount: Decimal
    damage_charges: Decimal
    advance_paid: Decimal
    balance_amount: Decimal
    status: BookingStatus
    notes: Optional[str] = None
    created_at: datetime
    updated_at: datetime
    items: list[BookingItemResponse] = []
    payments: list[PaymentResponse] = []


class DashboardSummaryResponse(BaseModel):
    today_dispatches_count: int
    today_returns_count: int
    active_bookings_count: int
    pending_balance_total: Decimal
    today_dispatches: list[BookingResponse]
    today_returns: list[BookingResponse]
