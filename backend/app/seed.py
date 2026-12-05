import asyncio
from datetime import date, timedelta
from decimal import Decimal

from sqlalchemy import select

from app.core.database import AsyncSessionLocal, Base, engine
from app.core.security import hash_password
from app.models.booking import Booking, BookingItem, BookingStatus
from app.models.inventory import InventoryCategory, InventoryItem
from app.models.payment import Payment, PaymentMode
from app.models.vendor import LanguagePref, Vendor
from app.services.subscription_service import create_trial_subscription


async def seed_demo_data() -> None:
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    async with AsyncSessionLocal() as db:
        existing = (
            await db.execute(select(Vendor).where(Vendor.phone == "9876543210"))
        ).scalar_one_or_none()
        if existing is not None:
            print("Demo vendor already seeded (phone: 9876543210).")
            return

        vendor = Vendor(
            business_name="Shree Ganesh Tent House",
            owner_name="Ramesh Sharma",
            phone="9876543210",
            password_hash=hash_password("password123"),
            city="Jaipur",
            upi_id="ganeshtent@upi",
            language_pref=LanguagePref.EN,
            is_active=True,
        )
        db.add(vendor)
        await db.flush()
        await create_trial_subscription(db, vendor.id)

        items = [
            InventoryItem(
                vendor_id=vendor.id,
                item_name="Plastic Chair",
                item_name_hi="प्लास्टिक कुर्सी",
                category=InventoryCategory.CHAIR,
                total_quantity=500,
                default_rate_per_day=Decimal("12.00"),
                damage_charge_per_unit=Decimal("250.00"),
            ),
            InventoryItem(
                vendor_id=vendor.id,
                item_name="Maharaja Waterproof Pandal (15x30)",
                item_name_hi="महाराजा वाटरप्रूफ पंडाल",
                category=InventoryCategory.TENT,
                total_quantity=12,
                default_rate_per_day=Decimal("2500.00"),
                damage_charge_per_unit=Decimal("3000.00"),
            ),
            InventoryItem(
                vendor_id=vendor.id,
                item_name="Steel Chafing Dish Set",
                item_name_hi="स्टील डोंगा सेट",
                category=InventoryCategory.UTENSILS,
                total_quantity=40,
                default_rate_per_day=Decimal("180.00"),
                damage_charge_per_unit=Decimal("800.00"),
            ),
            InventoryItem(
                vendor_id=vendor.id,
                item_name="LED Par Can Light",
                item_name_hi="एलईडी पार लाइट",
                category=InventoryCategory.LIGHTING,
                total_quantity=60,
                default_rate_per_day=Decimal("100.00"),
                damage_charge_per_unit=Decimal("600.00"),
            ),
            InventoryItem(
                vendor_id=vendor.id,
                item_name="Foam Gadda + Bedsheet",
                item_name_hi="फोम गद्दा और चादर",
                category=InventoryCategory.MATTRESS,
                total_quantity=150,
                default_rate_per_day=Decimal("45.00"),
                damage_charge_per_unit=Decimal("400.00"),
            ),
        ]
        db.add_all(items)
        await db.flush()

        today = date.today()
        b1 = Booking(
            vendor_id=vendor.id,
            customer_name="Amit Verma",
            customer_phone="9988776655",
            event_address="Sector 4, Malviya Nagar, Jaipur",
            start_date=today,
            end_date=today + timedelta(days=1),
            total_amount=Decimal("12400.00"),
            damage_charges=Decimal("0.00"),
            advance_paid=Decimal("5000.00"),
            balance_amount=Decimal("7400.00"),
            status=BookingStatus.BOOKED,
            items=[
                BookingItem(
                    item_id=items[0].id,
                    booked_qty=100,
                    rate_applied=items[0].default_rate_per_day,
                    damage_charge_applied=items[0].damage_charge_per_unit,
                ),
                BookingItem(
                    item_id=items[1].id,
                    booked_qty=2,
                    rate_applied=items[1].default_rate_per_day,
                    damage_charge_applied=items[1].damage_charge_per_unit,
                ),
            ],
        )
        db.add(b1)
        await db.flush()
        db.add(
            Payment(
                booking_id=b1.id,
                amount=Decimal("5000.00"),
                payment_mode=PaymentMode.UPI,
                notes="Advance booking amount",
            )
        )
        await db.commit()
        print("Seeded demo vendor (9876543210 / password123), 5 inventory items, and 1 booking.")


if __name__ == "__main__":
    asyncio.run(seed_demo_data())
