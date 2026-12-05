from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_vendor
from app.models.vendor import Vendor
from app.schemas.auth import (
    AuthResponse,
    OtpRequest,
    OtpVerifyLoginRequest,
    RefreshTokenRequest,
    TokenPairResponse,
    VendorLoginRequest,
    VendorRegisterRequest,
    VendorResponse,
    VendorUpdateRequest,
)
from app.services.auth_service import (
    generate_login_otp,
    login_vendor_with_password,
    refresh_access_token,
    register_vendor,
    verify_login_otp,
)

router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(
    payload: VendorRegisterRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    return await register_vendor(db, payload)


@router.post("/login", response_model=AuthResponse)
async def login(
    payload: VendorLoginRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    return await login_vendor_with_password(db, payload)


@router.post("/otp/request")
async def request_otp(
    payload: OtpRequest,
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    return await generate_login_otp(db, payload.phone)


@router.post("/otp/verify", response_model=AuthResponse)
async def verify_otp(
    payload: OtpVerifyLoginRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    return await verify_login_otp(db, payload.phone, payload.otp)


@router.post("/refresh", response_model=TokenPairResponse)
async def refresh_tokens(
    payload: RefreshTokenRequest,
    db: AsyncSession = Depends(get_db),
) -> TokenPairResponse:
    return await refresh_access_token(db, payload.refresh_token)


@router.get("/me", response_model=VendorResponse)
async def get_me(vendor: Vendor = Depends(get_current_vendor)) -> VendorResponse:
    return VendorResponse.model_validate(vendor)


@router.patch("/me", response_model=VendorResponse)
async def update_me(
    payload: VendorUpdateRequest,
    vendor: Vendor = Depends(get_current_vendor),
    db: AsyncSession = Depends(get_db),
) -> VendorResponse:
    update_data = payload.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        setattr(vendor, field, value)
    await db.commit()
    await db.refresh(vendor)
    return VendorResponse.model_validate(vendor)
