import enum
import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    String,
    Uuid,
    func,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base


class InventoryCategory(str, enum.Enum):
    CHAIR = "Chair"
    TENT = "Tent"
    UTENSILS = "Utensils"
    LIGHTING = "Lighting"
    MATTRESS = "Mattress"


class InventoryItem(Base):
    __tablename__ = "inventory_items"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    vendor_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("vendors.id", ondelete="CASCADE"), nullable=False, index=True
    )
    item_name: Mapped[str] = mapped_column(String(150), nullable=False)
    item_name_hi: Mapped[str | None] = mapped_column(String(150), nullable=True)
    category: Mapped[InventoryCategory] = mapped_column(
        Enum(
            InventoryCategory,
            name="inventory_category_enum",
            values_callable=lambda e: [m.value for m in e],
        ),
        nullable=False,
    )
    total_quantity: Mapped[int] = mapped_column(Integer, nullable=False)
    default_rate_per_day: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    damage_charge_per_unit: Mapped[Decimal] = mapped_column(
        Numeric(12, 2), default=Decimal("0.00"), nullable=False
    )
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now(), nullable=False
    )

    vendor: Mapped["Vendor"] = relationship(back_populates="inventory_items")
    booking_items: Mapped[list["BookingItem"]] = relationship(back_populates="item")

    __table_args__ = (
        CheckConstraint("total_quantity >= 0", name="ck_inventory_total_qty_non_negative"),
        CheckConstraint("default_rate_per_day >= 0", name="ck_inventory_rate_non_negative"),
        CheckConstraint("damage_charge_per_unit >= 0", name="ck_inventory_damage_non_negative"),
        Index("ix_inventory_vendor_category_active", "vendor_id", "category", "is_active"),
    )
