from datetime import datetime, timedelta, timezone
import logging
import secrets

from jose import JWTError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.exceptions import AppException
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    verify_password,
)
from app.models.vendor import Vendor
from app.schemas.auth import (
    AuthResponse,
    TokenPairResponse,
    VendorLoginRequest,
    VendorRegisterRequest,
    VendorResponse,
)
from app.services.subscription_service import (
    build_subscription_status_response,
    create_trial_subscription,
)

logger = logging.getLogger(__name__)
settings = get_settings()

# In-memory OTP store (replace with Redis in multi-worker production)
_OTP_STORE: dict[str, tuple[str, datetime]] = {}


def _build_token_pair(vendor: Vendor) -> TokenPairResponse:
    return TokenPairResponse(
        access_token=create_access_token(vendor.id, vendor.phone),
        refresh_token=create_refresh_token(vendor.id, vendor.phone),
        expires_in_seconds=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
    )


async def register_vendor(db: AsyncSession, payload: VendorRegisterRequest) -> AuthResponse:
    existing = (
        await db.execute(select(Vendor).where(Vendor.phone == payload.phone))
    ).scalar_one_or_none()
    if existing is not None:
        raise AppException(
            status_code=409,
            error_code="PHONE_ALREADY_REGISTERED",
            message="An account with this phone number already exists.",
        )

    vendor = Vendor(
        business_name=payload.business_name.strip(),
        owner_name=payload.owner_name.strip(),
        phone=payload.phone,
        password_hash=hash_password(payload.password),
        city=payload.city.strip(),
        upi_id=payload.upi_id.strip() if payload.upi_id else None,
        language_pref=payload.language_pref,
        is_active=True,
    )
    db.add(vendor)
    await db.flush()

    await create_trial_subscription(db, vendor.id)
    await db.commit()
    await db.refresh(vendor)

    sub_status = await build_subscription_status_response(db, vendor.id)
    return AuthResponse(
        vendor=VendorResponse.model_validate(vendor),
        tokens=_build_token_pair(vendor),
        subscription_status=sub_status.status.value,
        plan_type=sub_status.plan_type.value,
        trial_or_plan_end_date=sub_status.end_date,
    )


async def login_vendor_with_password(
    db: AsyncSession, payload: VendorLoginRequest
) -> AuthResponse:
    vendor = (
        await db.execute(select(Vendor).where(Vendor.phone == payload.phone))
    ).scalar_one_or_none()
    if vendor is None or not verify_password(payload.password, vendor.password_hash):
        raise AppException(
            status_code=401,
            error_code="INVALID_CREDENTIALS",
            message="Invalid phone number or password.",
        )
    if not vendor.is_active:
        raise AppException(
            status_code=403,
            error_code="ACCOUNT_DISABLED",
            message="Vendor account is disabled.",
        )

    sub_status = await build_subscription_status_response(db, vendor.id)
    await db.commit()
    return AuthResponse(
        vendor=VendorResponse.model_validate(vendor),
        tokens=_build_token_pair(vendor),
        subscription_status=sub_status.status.value,
        plan_type=sub_status.plan_type.value,
        trial_or_plan_end_date=sub_status.end_date,
    )


async def generate_login_otp(db: AsyncSession, phone: str) -> dict[str, str]:
    vendor = (
        await db.execute(select(Vendor).where(Vendor.phone == phone))
    ).scalar_one_or_none()
    if vendor is None:
        raise AppException(
            status_code=404,
            error_code="VENDOR_NOT_FOUND",
            message="No vendor account registered with this phone number.",
        )

    otp = f"{secrets.randbelow(900000) + 100000}"
    expires_at = datetime.now(timezone.utc) + timedelta(minutes=settings.OTP_EXPIRE_MINUTES)
    _OTP_STORE[phone] = (otp, expires_at)

    # Integrate MSG91 / Twilio / Fast2SMS here in production
    logger.info("OTP generated for %s (expires %s)", phone, expires_at.isoformat())
    response: dict[str, str] = {"message": "OTP sent successfully."}
    if settings.ENVIRONMENT == "development":
        response["dev_otp"] = otp
    return response


async def verify_login_otp(db: AsyncSession, phone: str, otp: str) -> AuthResponse:
    record = _OTP_STORE.get(phone)
    if record is None:
        raise AppException(
            status_code=401,
            error_code="OTP_INVALID",
            message="OTP not requested or expired.",
        )
    expected_otp, expires_at = record
    if datetime.now(timezone.utc) > expires_at or not secrets.compare_digest(expected_otp, otp):
        raise AppException(
            status_code=401,
            error_code="OTP_INVALID",
            message="Invalid or expired OTP.",
        )
    _OTP_STORE.pop(phone, None)

    vendor = (
        await db.execute(select(Vendor).where(Vendor.phone == phone))
    ).scalar_one_or_none()
    if vendor is None or not vendor.is_active:
        raise AppException(
            status_code=401,
            error_code="VENDOR_NOT_FOUND",
            message="Vendor account unavailable.",
        )

    sub_status = await build_subscription_status_response(db, vendor.id)
    await db.commit()
    return AuthResponse(
        vendor=VendorResponse.model_validate(vendor),
        tokens=_build_token_pair(vendor),
        subscription_status=sub_status.status.value,
        plan_type=sub_status.plan_type.value,
        trial_or_plan_end_date=sub_status.end_date,
    )


async def refresh_access_token(db: AsyncSession, refresh_token: str) -> TokenPairResponse:
    try:
        payload = decode_token(refresh_token, expected_type="refresh")
        vendor_id = payload["sub"]
    except (JWTError, KeyError) as exc:
        raise AppException(
            status_code=401,
            error_code="INVALID_REFRESH_TOKEN",
            message="Invalid or expired refresh token.",
        ) from exc

    import uuid
    vendor = (
        await db.execute(select(Vendor).where(Vendor.id == uuid.UUID(vendor_id)))
    ).scalar_one_or_none()
    if vendor is None or not vendor.is_active:
        raise AppException(
            status_code=401,
            error_code="VENDOR_NOT_FOUND",
            message="Vendor account unavailable.",
        )
    return _build_token_pair(vendor)
