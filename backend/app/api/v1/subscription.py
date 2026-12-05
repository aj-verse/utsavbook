from fastapi import APIRouter, Depends
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_vendor
from app.models.vendor import Vendor
from app.schemas.subscription import (
    CreateOrderRequest,
    CreateOrderResponse,
    SubscriptionStatusResponse,
    VerifyPaymentRequest,
)
from app.services.subscription_service import (
    build_subscription_status_response,
    create_razorpay_order,
    verify_and_activate_subscription,
)

router = APIRouter(prefix="/subscription", tags=["Subscription"])


@router.get("/status", response_model=SubscriptionStatusResponse)
async def get_subscription_status(
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> SubscriptionStatusResponse:
    response = await build_subscription_status_response(db, vendor.id)
    await db.commit()
    return response


@router.post("/create-order", response_model=CreateOrderResponse)
async def create_subscription_order(
    payload: CreateOrderRequest,
    vendor: Vendor = Depends(get_current_vendor),
) -> CreateOrderResponse:
    return create_razorpay_order(vendor, payload.plan_type)


@router.post("/verify", response_model=SubscriptionStatusResponse)
async def verify_subscription_payment(
    payload: VerifyPaymentRequest,
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> SubscriptionStatusResponse:
    return await verify_and_activate_subscription(
        db=db,
        vendor=vendor,
        plan_type=payload.plan_type,
        razorpay_order_id=payload.razorpay_order_id,
        razorpay_payment_id=payload.razorpay_payment_id,
        razorpay_signature=payload.razorpay_signature,
    )
