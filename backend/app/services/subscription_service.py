import hashlib
import hmac
from datetime import datetime, timedelta, timezone
import uuid

from sqlalchemy import desc, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.exceptions import AppException
from app.models.subscription import PlanType, Subscription, SubscriptionStatus
from app.models.vendor import Vendor
from app.schemas.subscription import CreateOrderResponse, SubscriptionStatusResponse

settings = get_settings()

PLAN_CONFIG = {
    PlanType.MONTHLY_499.value: {
        "enum": PlanType.MONTHLY_499,
        "amount_paise": settings.MONTHLY_PLAN_PRICE_PAISE,
        "duration_days": 30,
    },
    PlanType.YEARLY_4999.value: {
        "enum": PlanType.YEARLY_4999,
        "amount_paise": settings.YEARLY_PLAN_PRICE_PAISE,
        "duration_days": 365,
    },
}


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _ensure_aware(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


async def create_trial_subscription(db: AsyncSession, vendor_id: uuid.UUID) -> Subscription:
    now = _utcnow()
    trial = Subscription(
        vendor_id=vendor_id,
        plan_type=PlanType.TRIAL,
        status=SubscriptionStatus.ACTIVE,
        start_date=now,
        end_date=now + timedelta(days=settings.FREE_TRIAL_DAYS),
    )
    db.add(trial)
    await db.flush()
    return trial


async def get_latest_subscription(db: AsyncSession, vendor_id: uuid.UUID) -> Subscription | None:
    stmt = (
        select(Subscription)
        .where(Subscription.vendor_id == vendor_id)
        .order_by(desc(Subscription.end_date), desc(Subscription.created_at))
        .limit(1)
    )
    sub = (await db.execute(stmt)).scalar_one_or_none()
    if sub is not None:
        now = _utcnow()
        end_dt = _ensure_aware(sub.end_date)
        if sub.status == SubscriptionStatus.ACTIVE and end_dt < now:
            sub.status = SubscriptionStatus.EXPIRED
            await db.flush()
    return sub


async def is_vendor_subscription_active(db: AsyncSession, vendor_id: uuid.UUID) -> bool:
    sub = await get_latest_subscription(db, vendor_id)
    if sub is None:
        return False
    now = _utcnow()
    return sub.status == SubscriptionStatus.ACTIVE and _ensure_aware(sub.end_date) >= now


async def build_subscription_status_response(
    db: AsyncSession, vendor_id: uuid.UUID
) -> SubscriptionStatusResponse:
    sub = await get_latest_subscription(db, vendor_id)
    now = _utcnow()
    if sub is None:
        return SubscriptionStatusResponse(
            id=None,
            vendor_id=vendor_id,
            plan_type=PlanType.TRIAL,
            status=SubscriptionStatus.EXPIRED,
            start_date=now,
            end_date=now,
            days_remaining=0,
            is_write_allowed=False,
            razorpay_subscription_id=None,
        )

    end_dt = _ensure_aware(sub.end_date)
    remaining_seconds = (end_dt - now).total_seconds()
    days_remaining = max(0, int((remaining_seconds + 86399) // 86400)) if remaining_seconds > 0 else 0
    is_active = sub.status == SubscriptionStatus.ACTIVE and end_dt >= now

    return SubscriptionStatusResponse(
        id=sub.id,
        vendor_id=vendor_id,
        plan_type=sub.plan_type,
        status=sub.status if is_active else SubscriptionStatus.EXPIRED,
        start_date=_ensure_aware(sub.start_date),
        end_date=end_dt,
        days_remaining=days_remaining,
        is_write_allowed=is_active,
        razorpay_subscription_id=sub.razorpay_subscription_id,
    )


def _has_real_razorpay_keys() -> bool:
    return bool(
        settings.RAZORPAY_KEY_ID
        and settings.RAZORPAY_KEY_SECRET
        and "placeholder" not in settings.RAZORPAY_KEY_ID
        and "placeholder" not in settings.RAZORPAY_KEY_SECRET
    )


def create_razorpay_order(vendor: Vendor, plan_type: str) -> CreateOrderResponse:
    plan = PLAN_CONFIG.get(plan_type)
    if not plan:
        raise AppException(status_code=400, error_code="INVALID_PLAN", message="Unsupported subscription plan.")

    amount_paise = plan["amount_paise"]
    receipt = f"tent_{str(vendor.id)[:8]}_{int(_utcnow().timestamp())}"

    if _has_real_razorpay_keys():
        import razorpay

        client = razorpay.Client(auth=(settings.RAZORPAY_KEY_ID, settings.RAZORPAY_KEY_SECRET))
        order = client.order.create(
            {
                "amount": amount_paise,
                "currency": "INR",
                "receipt": receipt,
                "notes": {
                    "vendor_id": str(vendor.id),
                    "plan_type": plan_type,
                    "phone": vendor.phone,
                },
            }
        )
        order_id = order["id"]
        key_id = settings.RAZORPAY_KEY_ID
    else:
        if settings.ENVIRONMENT == "production" and not settings.ALLOW_DEMO_CHECKOUT:
            raise AppException(
                status_code=500,
                error_code="RAZORPAY_NOT_CONFIGURED",
                message="Payment gateway is not configured.",
            )
        order_id = f"order_dev_{uuid.uuid4().hex[:14]}"
        key_id = settings.RAZORPAY_KEY_ID or "rzp_test_dev_key"

    return CreateOrderResponse(
        order_id=order_id,
        amount_paise=amount_paise,
        currency="INR",
        plan_type=plan["enum"],
        razorpay_key_id=key_id,
        vendor_name=vendor.owner_name,
        vendor_phone=vendor.phone,
    )


async def verify_and_activate_subscription(
    db: AsyncSession,
    vendor: Vendor,
    plan_type: str,
    razorpay_order_id: str,
    razorpay_payment_id: str,
    razorpay_signature: str,
) -> SubscriptionStatusResponse:
    plan = PLAN_CONFIG.get(plan_type)
    if not plan:
        raise AppException(status_code=400, error_code="INVALID_PLAN", message="Unsupported subscription plan.")

    if _has_real_razorpay_keys():
        payload = f"{razorpay_order_id}|{razorpay_payment_id}".encode("utf-8")
        expected_signature = hmac.new(
            settings.RAZORPAY_KEY_SECRET.encode("utf-8"),
            payload,
            hashlib.sha256,
        ).hexdigest()
        if not hmac.compare_digest(expected_signature, razorpay_signature):
            raise AppException(
                status_code=400,
                error_code="INVALID_PAYMENT_SIGNATURE",
                message="Razorpay payment signature verification failed.",
            )

    now = _utcnow()
    latest = await get_latest_subscription(db, vendor.id)
    start_dt = now
    if latest and latest.status == SubscriptionStatus.ACTIVE and _ensure_aware(latest.end_date) > now:
        # Extend from current active expiry so user never loses remaining days
        start_dt = _ensure_aware(latest.end_date)
    elif latest and latest.status == SubscriptionStatus.ACTIVE:
        latest.status = SubscriptionStatus.EXPIRED

    if latest and latest.status == SubscriptionStatus.ACTIVE:
        latest.status = SubscriptionStatus.EXPIRED

    end_dt = start_dt + timedelta(days=plan["duration_days"])
    new_sub = Subscription(
        vendor_id=vendor.id,
        plan_type=plan["enum"],
        status=SubscriptionStatus.ACTIVE,
        start_date=now,
        end_date=end_dt,
        razorpay_order_id=razorpay_order_id,
        razorpay_payment_id=razorpay_payment_id,
        razorpay_subscription_id=razorpay_order_id,
    )
    db.add(new_sub)
    await db.commit()
    return await build_subscription_status_response(db, vendor.id)
