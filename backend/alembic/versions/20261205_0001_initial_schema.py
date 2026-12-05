"""initial schema

Revision ID: 0001_initial
Revises:
Create Date: 2026-12-05 11:58:00.000000
"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "0001_initial"
down_revision: Union[str, None] = None
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "vendors",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("business_name", sa.String(length=150), nullable=False),
        sa.Column("owner_name", sa.String(length=120), nullable=False),
        sa.Column("phone", sa.String(length=15), nullable=False),
        sa.Column("password_hash", sa.String(length=255), nullable=False),
        sa.Column("city", sa.String(length=100), nullable=False),
        sa.Column("upi_id", sa.String(length=100), nullable=True),
        sa.Column(
            "language_pref",
            sa.Enum("en", "hi", name="language_pref_enum"),
            nullable=False,
        ),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("phone"),
    )
    op.create_index("ix_vendors_phone", "vendors", ["phone"], unique=True)
    op.create_index("ix_vendors_phone_active", "vendors", ["phone", "is_active"], unique=False)

    op.create_table(
        "subscriptions",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("vendor_id", sa.Uuid(), nullable=False),
        sa.Column(
            "plan_type",
            sa.Enum("monthly_499", "yearly_4999", "trial", name="plan_type_enum"),
            nullable=False,
        ),
        sa.Column(
            "status",
            sa.Enum("active", "expired", name="subscription_status_enum"),
            nullable=False,
        ),
        sa.Column("start_date", sa.DateTime(timezone=True), nullable=False),
        sa.Column("end_date", sa.DateTime(timezone=True), nullable=False),
        sa.Column("razorpay_subscription_id", sa.String(length=120), nullable=True),
        sa.Column("razorpay_order_id", sa.String(length=120), nullable=True),
        sa.Column("razorpay_payment_id", sa.String(length=120), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.ForeignKeyConstraint(["vendor_id"], ["vendors.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_subscriptions_vendor_id", "subscriptions", ["vendor_id"], unique=False)
    op.create_index(
        "ix_subscriptions_vendor_status_end",
        "subscriptions",
        ["vendor_id", "status", "end_date"],
        unique=False,
    )

    op.create_table(
        "inventory_items",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("vendor_id", sa.Uuid(), nullable=False),
        sa.Column("item_name", sa.String(length=150), nullable=False),
        sa.Column("item_name_hi", sa.String(length=150), nullable=True),
        sa.Column(
            "category",
            sa.Enum("Chair", "Tent", "Utensils", "Lighting", "Mattress", name="inventory_category_enum"),
            nullable=False,
        ),
        sa.Column("total_quantity", sa.Integer(), nullable=False),
        sa.Column("default_rate_per_day", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("damage_charge_per_unit", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.CheckConstraint("total_quantity >= 0", name="ck_inventory_total_qty_non_negative"),
        sa.CheckConstraint("default_rate_per_day >= 0", name="ck_inventory_rate_non_negative"),
        sa.CheckConstraint("damage_charge_per_unit >= 0", name="ck_inventory_damage_non_negative"),
        sa.ForeignKeyConstraint(["vendor_id"], ["vendors.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_inventory_items_vendor_id", "inventory_items", ["vendor_id"], unique=False)
    op.create_index(
        "ix_inventory_vendor_category_active",
        "inventory_items",
        ["vendor_id", "category", "is_active"],
        unique=False,
    )

    op.create_table(
        "bookings",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("vendor_id", sa.Uuid(), nullable=False),
        sa.Column("customer_name", sa.String(length=150), nullable=False),
        sa.Column("customer_phone", sa.String(length=15), nullable=False),
        sa.Column("event_address", sa.Text(), nullable=False),
        sa.Column("start_date", sa.Date(), nullable=False),
        sa.Column("end_date", sa.Date(), nullable=False),
        sa.Column("total_amount", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("damage_charges", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("advance_paid", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("balance_amount", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column(
            "status",
            sa.Enum("booked", "dispatched", "returned", "completed", "cancelled", name="booking_status_enum"),
            nullable=False,
        ),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.CheckConstraint("end_date >= start_date", name="ck_bookings_valid_date_range"),
        sa.CheckConstraint("total_amount >= 0", name="ck_bookings_total_non_negative"),
        sa.CheckConstraint("advance_paid >= 0", name="ck_bookings_advance_non_negative"),
        sa.ForeignKeyConstraint(["vendor_id"], ["vendors.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_bookings_customer_phone", "bookings", ["customer_phone"], unique=False)
    op.create_index("ix_bookings_vendor_id", "bookings", ["vendor_id"], unique=False)
    op.create_index("ix_bookings_vendor_phone", "bookings", ["vendor_id", "customer_phone"], unique=False)
    op.create_index(
        "ix_bookings_vendor_dates_status",
        "bookings",
        ["vendor_id", "start_date", "end_date", "status"],
        unique=False,
    )

    op.create_table(
        "booking_items",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("booking_id", sa.Uuid(), nullable=False),
        sa.Column("item_id", sa.Uuid(), nullable=False),
        sa.Column("booked_qty", sa.Integer(), nullable=False),
        sa.Column("returned_qty", sa.Integer(), nullable=False),
        sa.Column("damaged_qty", sa.Integer(), nullable=False),
        sa.Column("rate_applied", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column("damage_charge_applied", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.CheckConstraint("booked_qty > 0", name="ck_booking_items_booked_positive"),
        sa.CheckConstraint("returned_qty >= 0", name="ck_booking_items_returned_non_negative"),
        sa.CheckConstraint("damaged_qty >= 0", name="ck_booking_items_damaged_non_negative"),
        sa.CheckConstraint(
            "returned_qty + damaged_qty <= booked_qty",
            name="ck_booking_items_return_plus_damage_lte_booked",
        ),
        sa.ForeignKeyConstraint(["booking_id"], ["bookings.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["item_id"], ["inventory_items.id"], ondelete="RESTRICT"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_booking_items_booking_id", "booking_items", ["booking_id"], unique=False)
    op.create_index("ix_booking_items_item_id", "booking_items", ["item_id"], unique=False)
    op.create_index("ix_booking_items_item_booking", "booking_items", ["item_id", "booking_id"], unique=False)

    op.create_table(
        "payments",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("booking_id", sa.Uuid(), nullable=False),
        sa.Column("amount", sa.Numeric(precision=12, scale=2), nullable=False),
        sa.Column(
            "payment_mode",
            sa.Enum("Cash", "UPI", "Bank", name="payment_mode_enum"),
            nullable=False,
        ),
        sa.Column(
            "payment_date",
            sa.DateTime(timezone=True),
            server_default=sa.text("CURRENT_TIMESTAMP"),
            nullable=False,
        ),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.CheckConstraint("amount > 0", name="ck_payments_amount_positive"),
        sa.ForeignKeyConstraint(["booking_id"], ["bookings.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_payments_booking_id", "payments", ["booking_id"], unique=False)
    op.create_index("ix_payments_booking_date", "payments", ["booking_id", "payment_date"], unique=False)


def downgrade() -> None:
    op.drop_table("payments")
    op.drop_table("booking_items")
    op.drop_table("bookings")
    op.drop_table("inventory_items")
    op.drop_table("subscriptions")
    op.drop_table("vendors")
