import uuid
from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, ConfigDict

from app.models.subscription import PlanType, SubscriptionStatus


class SubscriptionStatusResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: Optional[uuid.UUID] = None
    vendor_id: uuid.UUID
    plan_type: PlanType
    status: SubscriptionStatus
    start_date: datetime
    end_date: datetime
    days_remaining: int
    is_write_allowed: bool
    razorpay_subscription_id: Optional[str] = None


class CreateOrderRequest(BaseModel):
    plan_type: Literal["monthly_499", "yearly_4999"]


class CreateOrderResponse(BaseModel):
    order_id: str
    amount_paise: int
    currency: str = "INR"
    plan_type: PlanType
    razorpay_key_id: str
    vendor_name: str
    vendor_phone: str


class VerifyPaymentRequest(BaseModel):
    plan_type: Literal["monthly_499", "yearly_4999"]
    razorpay_order_id: str
    razorpay_payment_id: str
    razorpay_signature: str
