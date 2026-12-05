import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field

from app.models.inventory import InventoryCategory


class InventoryCreateRequest(BaseModel):
    item_name: str = Field(..., min_length=1, max_length=150)
    item_name_hi: Optional[str] = Field(default=None, max_length=150)
    category: InventoryCategory
    total_quantity: int = Field(..., ge=0, le=1_000_000)
    default_rate_per_day: Decimal = Field(..., ge=0, max_digits=12, decimal_places=2)
    damage_charge_per_unit: Decimal = Field(default=Decimal("0.00"), ge=0, max_digits=12, decimal_places=2)


class InventoryUpdateRequest(BaseModel):
    item_name: Optional[str] = Field(default=None, min_length=1, max_length=150)
    item_name_hi: Optional[str] = Field(default=None, max_length=150)
    category: Optional[InventoryCategory] = None
    total_quantity: Optional[int] = Field(default=None, ge=0, le=1_000_000)
    default_rate_per_day: Optional[Decimal] = Field(default=None, ge=0, max_digits=12, decimal_places=2)
    damage_charge_per_unit: Optional[Decimal] = Field(default=None, ge=0, max_digits=12, decimal_places=2)
    is_active: Optional[bool] = None


class InventoryItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    vendor_id: uuid.UUID
    item_name: str
    item_name_hi: Optional[str] = None
    category: InventoryCategory
    total_quantity: int
    default_rate_per_day: Decimal
    damage_charge_per_unit: Decimal
    is_active: bool
    created_at: datetime
    updated_at: datetime


class InventoryAvailabilityItem(BaseModel):
    item_id: uuid.UUID
    item_name: str
    item_name_hi: Optional[str] = None
    category: InventoryCategory
    total_quantity: int
    booked_quantity: int
    available_quantity: int
    default_rate_per_day: Decimal
    damage_charge_per_unit: Decimal


class InventoryAvailabilityResponse(BaseModel):
    start_date: date
    end_date: date
    items: list[InventoryAvailabilityItem]
