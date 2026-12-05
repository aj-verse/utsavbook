from datetime import datetime, timedelta, timezone
import uuid

from httpx import ASGITransport, AsyncClient
import pytest
import pytest_asyncio
from sqlalchemy import update
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.core.database import Base, get_db
from app.main import create_app
from app.models.subscription import Subscription, SubscriptionStatus


@pytest_asyncio.fixture()
async def test_ctx():
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", future=True)
    session_factory = async_sessionmaker(
        bind=engine, class_=AsyncSession, expire_on_commit=False, autoflush=False
    )
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    app = create_app()
    app.state.session_factory = session_factory

    async def override_get_db():
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db] = override_get_db

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        yield client, session_factory

    await engine.dispose()


async def _register_vendor(
    client: AsyncClient,
    phone: str = "8840870018",
    business_name: str = "Shree Ganesh Tent House",
):
    res = await client.post(
        "/api/v1/auth/register",
        json={
            "business_name": business_name,
            "owner_name": "Ramesh Sharma",
            "phone": phone,
            "password": "password123",
            "city": "Jaipur",
            "upi_id": "ganeshtent@upi",
            "language_pref": "hi",
        },
    )
    assert res.status_code == 201, res.text
    return res.json()


@pytest.mark.asyncio
async def test_register_trial_inventory_and_double_booking_prevention(test_ctx):
    client, _ = test_ctx
    auth = await _register_vendor(client, phone="8840870018")
    assert auth["plan_type"] == "trial"
    assert auth["subscription_status"] == "active"
    headers = {"Authorization": f"Bearer {auth['tokens']['access_token']}"}

    # Add Plastic Chairs (total 100, rate 15/day, damage 250/unit)
    inv_res = await client.post(
        "/api/v1/inventory",
        headers=headers,
        json={
            "item_name": "Plastic Chair",
            "item_name_hi": "प्लास्टिक कुर्सी",
            "category": "Chair",
            "total_quantity": 100,
            "default_rate_per_day": 15.0,
            "damage_charge_per_unit": 250.0,
        },
    )
    assert inv_res.status_code == 201, inv_res.text
    chair_id = inv_res.json()["id"]

    # Booking 1: 70 chairs from 2026-12-10 to 2026-12-12 (3 days -> 70 * 15 * 3 = 3150)
    b1 = await client.post(
        "/api/v1/bookings",
        headers=headers,
        json={
            "customer_name": "Amit Verma",
            "customer_phone": "9988776655",
            "event_address": "Malviya Nagar, Jaipur",
            "start_date": "2026-12-10",
            "end_date": "2026-12-12",
            "advance_paid": 1000.0,
            "payment_mode": "UPI",
            "items": [{"item_id": chair_id, "booked_qty": 70}],
        },
    )
    assert b1.status_code == 201, b1.text
    b1_data = b1.json()
    assert float(b1_data["total_amount"]) == 3150.0
    assert float(b1_data["balance_amount"]) == 2150.0

    # Check availability for overlapping date 2026-12-11..2026-12-13 -> only 30 left
    avail = await client.get(
        "/api/v1/inventory/availability?start_date=2026-12-11&end_date=2026-12-13",
        headers=headers,
    )
    assert avail.status_code == 200
    assert avail.json()["items"][0]["available_quantity"] == 30

    # Booking 2 overlapping for 40 chairs -> MUST fail with 409 INSUFFICIENT_STOCK
    b2_fail = await client.post(
        "/api/v1/bookings",
        headers=headers,
        json={
            "customer_name": "Suresh Gupta",
            "customer_phone": "9123456789",
            "event_address": "Vaishali Nagar, Jaipur",
            "start_date": "2026-12-11",
            "end_date": "2026-12-13",
            "advance_paid": 0,
            "items": [{"item_id": chair_id, "booked_qty": 40}],
        },
    )
    assert b2_fail.status_code == 409
    assert b2_fail.json()["error_code"] == "INSUFFICIENT_STOCK"

    # Booking 3 non-overlapping (2026-12-13..2026-12-14) for 100 chairs -> MUST succeed
    b3_ok = await client.post(
        "/api/v1/bookings",
        headers=headers,
        json={
            "customer_name": "Meera Joshi",
            "customer_phone": "9811223344",
            "event_address": "Mansarovar, Jaipur",
            "start_date": "2026-12-13",
            "end_date": "2026-12-14",
            "advance_paid": 500,
            "items": [{"item_id": chair_id, "booked_qty": 100}],
        },
    )
    assert b3_ok.status_code == 201


@pytest.mark.asyncio
async def test_dispatch_return_damage_and_payment_flow(test_ctx):
    client, _ = test_ctx
    auth = await _register_vendor(client, phone="9876500001")
    headers = {"Authorization": f"Bearer {auth['tokens']['access_token']}"}

    inv_res = await client.post(
        "/api/v1/inventory",
        headers=headers,
        json={
            "item_name": "Maharaja Tent",
            "category": "Tent",
            "total_quantity": 10,
            "default_rate_per_day": 1000.0,
            "damage_charge_per_unit": 500.0,
        },
    )
    tent_id = inv_res.json()["id"]

    booking_res = await client.post(
        "/api/v1/bookings",
        headers=headers,
        json={
            "customer_name": "Karan Singh",
            "customer_phone": "9876511111",
            "event_address": "C-Scheme, Jaipur",
            "start_date": "2026-12-20",
            "end_date": "2026-12-21",
            "advance_paid": 1000.0,
            "items": [{"item_id": tent_id, "booked_qty": 2}],
        },
    )
    booking = booking_res.json()
    booking_id = booking["id"]
    booking_item_id = booking["items"][0]["id"]
    # 2 tents * 1000/day * 2 days = 4000; advance 1000; balance 3000

    disp = await client.post(f"/api/v1/bookings/{booking_id}/dispatch", headers=headers)
    assert disp.status_code == 200
    assert disp.json()["status"] == "dispatched"

    # Return 1 good, 1 damaged -> damage_charges = 500 -> grand_total = 4500 -> balance = 3500
    ret = await client.post(
        f"/api/v1/bookings/{booking_id}/return",
        headers=headers,
        json={
            "items": [
                {
                    "booking_item_id": booking_item_id,
                    "returned_qty": 1,
                    "damaged_qty": 1,
                }
            ],
            "extra_payment_amount": 500.0,
            "payment_mode": "Cash",
        },
    )
    assert ret.status_code == 200, ret.text
    ret_data = ret.json()
    assert float(ret_data["damage_charges"]) == 500.0
    assert float(ret_data["balance_amount"]) == 3000.0
    assert ret_data["status"] == "returned"

    # Pay remaining 3000 via UPI -> status becomes completed
    pay = await client.post(
        f"/api/v1/bookings/{booking_id}/payments",
        headers=headers,
        json={"amount": 3000.0, "payment_mode": "UPI", "notes": "Final settlement"},
    )
    assert pay.status_code == 200
    assert float(pay.json()["balance_amount"]) == 0.0
    assert pay.json()["status"] == "completed"


@pytest.mark.asyncio
async def test_subscription_expiry_middleware_and_tenant_isolation(test_ctx):
    client, session_factory = test_ctx
    auth_a = await _register_vendor(client, phone="9876543211", business_name="Vendor A")
    auth_b = await _register_vendor(client, phone="9876543212", business_name="Vendor B")
    headers_a = {"Authorization": f"Bearer {auth_a['tokens']['access_token']}"}
    headers_b = {"Authorization": f"Bearer {auth_b['tokens']['access_token']}"}

    # Vendor A adds item
    item_a = await client.post(
        "/api/v1/inventory",
        headers=headers_a,
        json={
            "item_name": "LED Par Light",
            "category": "Lighting",
            "total_quantity": 25,
            "default_rate_per_day": 120.0,
            "damage_charge_per_unit": 400.0,
        },
    )
    assert item_a.status_code == 201
    item_a_id = item_a.json()["id"]

    # Vendor B cannot see or update Vendor A's item
    list_b = await client.get("/api/v1/inventory", headers=headers_b)
    assert list_b.status_code == 200
    assert len(list_b.json()) == 0
    upd_b = await client.put(
        f"/api/v1/inventory/{item_a_id}",
        headers=headers_b,
        json={"total_quantity": 999},
    )
    assert upd_b.status_code == 404

    # Expire Vendor A's trial in DB
    async with session_factory() as db:
        await db.execute(
            update(Subscription)
            .where(Subscription.vendor_id == uuid.UUID(auth_a["vendor"]["id"]))
            .values(
                end_date=datetime.now(timezone.utc) - timedelta(days=1),
                status=SubscriptionStatus.EXPIRED,
            )
        )
        await db.commit()

    # GET still works
    get_res = await client.get("/api/v1/inventory", headers=headers_a)
    assert get_res.status_code == 200

    # Write blocked with 402 SUBSCRIPTION_EXPIRED
    blocked = await client.post(
        "/api/v1/inventory",
        headers=headers_a,
        json={
            "item_name": "New Mattress",
            "category": "Mattress",
            "total_quantity": 50,
            "default_rate_per_day": 40.0,
            "damage_charge_per_unit": 200.0,
        },
    )
    assert blocked.status_code == 402
    assert blocked.json()["error_code"] == "SUBSCRIPTION_EXPIRED"

    # Renew subscription via /subscription/create-order & /subscription/verify
    order = await client.post(
        "/api/v1/subscription/create-order",
        headers=headers_a,
        json={"plan_type": "monthly_499"},
    )
    assert order.status_code == 200
    order_id = order.json()["order_id"]

    verify = await client.post(
        "/api/v1/subscription/verify",
        headers=headers_a,
        json={
            "plan_type": "monthly_499",
            "razorpay_order_id": order_id,
            "razorpay_payment_id": "pay_dev_12345",
            "razorpay_signature": "dev_sig",
        },
    )
    assert verify.status_code == 200
    assert verify.json()["is_write_allowed"] is True

    # Write succeeds again
    unblocked = await client.post(
        "/api/v1/inventory",
        headers=headers_a,
        json={
            "item_name": "New Mattress",
            "category": "Mattress",
            "total_quantity": 50,
            "default_rate_per_day": 40.0,
            "damage_charge_per_unit": 200.0,
        },
    )
    assert unblocked.status_code == 201


@pytest.mark.asyncio
async def test_edit_and_increase_booking_items(test_ctx):
    client, _ = test_ctx
    auth = await _register_vendor(client, phone="8840870099")
    headers = {"Authorization": f"Bearer {auth['tokens']['access_token']}"}

    c_res = await client.post(
        "/api/v1/inventory",
        headers=headers,
        json={
            "item_name": "Plastic Chair",
            "category": "Chair",
            "total_quantity": 100,
            "default_rate_per_day": 10.0,
            "damage_charge_per_unit": 200.0,
        },
    )
    chair_id = c_res.json()["id"]

    l_res = await client.post(
        "/api/v1/inventory",
        headers=headers,
        json={
            "item_name": "LED Light",
            "category": "Lighting",
            "total_quantity": 20,
            "default_rate_per_day": 100.0,
            "damage_charge_per_unit": 500.0,
        },
    )
    light_id = l_res.json()["id"]

    # Initial booking: 40 chairs for 2 days (total 800, advance 300 -> balance 500)
    b = await client.post(
        "/api/v1/bookings",
        headers=headers,
        json={
            "customer_name": "Rohan Das",
            "customer_phone": "9876541230",
            "event_address": "Tonk Road, Jaipur",
            "start_date": "2026-12-22",
            "end_date": "2026-12-23",
            "advance_paid": 300.0,
            "items": [{"item_id": chair_id, "booked_qty": 40}],
        },
    )
    assert b.status_code == 201
    booking_id = b.json()["id"]

    # Increase chairs 40 -> 80 AND add 5 LED lights -> 2 days * (80*10 + 5*100) = 2600 -> balance 2300
    upd = await client.put(
        f"/api/v1/bookings/{booking_id}/items",
        headers=headers,
        json={
            "items": [
                {"item_id": chair_id, "booked_qty": 80},
                {"item_id": light_id, "booked_qty": 5},
            ]
        },
    )
    assert upd.status_code == 200, upd.text
    upd_data = upd.json()
    assert float(upd_data["total_amount"]) == 2600.0
    assert float(upd_data["balance_amount"]) == 2300.0
    assert len(upd_data["items"]) == 2

    # Trying to exceed total stock (120 chairs when 100 exist) fails with 409
    fail = await client.put(
        f"/api/v1/bookings/{booking_id}/items",
        headers=headers,
        json={"items": [{"item_id": chair_id, "booked_qty": 120}]},
    )
    assert fail.status_code == 409
    assert fail.json()["error_code"] == "INSUFFICIENT_STOCK"
