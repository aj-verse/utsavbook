import re
import uuid
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.vendor import LanguagePref


def normalize_indian_phone(phone: str) -> str:
    digits = re.sub(r"\D", "", phone.strip())
    if len(digits) == 12 and digits.startswith("91"):
        digits = digits[2:]
    elif len(digits) == 11 and digits.startswith("0"):
        digits = digits[1:]
    if len(digits) != 10 or digits[0] not in "6789":
        raise ValueError("Please provide a valid 10-digit Indian mobile number.")
    return digits


class VendorRegisterRequest(BaseModel):
    business_name: str = Field(..., min_length=2, max_length=150)
    owner_name: str = Field(..., min_length=2, max_length=120)
    phone: str = Field(..., min_length=10, max_length=15)
    password: str = Field(..., min_length=6, max_length=128)
    city: str = Field(..., min_length=2, max_length=100)
    upi_id: Optional[str] = Field(default=None, max_length=100)
    language_pref: LanguagePref = LanguagePref.EN

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_indian_phone(v)


class VendorLoginRequest(BaseModel):
    phone: str = Field(..., min_length=10, max_length=15)
    password: str = Field(..., min_length=1, max_length=128)

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_indian_phone(v)


class OtpRequest(BaseModel):
    phone: str = Field(..., min_length=10, max_length=15)

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_indian_phone(v)


class OtpVerifyLoginRequest(BaseModel):
    phone: str = Field(..., min_length=10, max_length=15)
    otp: str = Field(..., min_length=4, max_length=8)

    @field_validator("phone")
    @classmethod
    def validate_phone(cls, v: str) -> str:
        return normalize_indian_phone(v)


class RefreshTokenRequest(BaseModel):
    refresh_token: str = Field(..., min_length=10)


class VendorUpdateRequest(BaseModel):
    business_name: Optional[str] = Field(default=None, min_length=2, max_length=150)
    owner_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    city: Optional[str] = Field(default=None, min_length=2, max_length=100)
    upi_id: Optional[str] = Field(default=None, max_length=100)
    language_pref: Optional[LanguagePref] = None


class VendorResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    business_name: str
    owner_name: str
    phone: str
    city: str
    upi_id: Optional[str] = None
    language_pref: LanguagePref
    is_active: bool
    created_at: datetime


class TokenPairResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in_seconds: int


class AuthResponse(BaseModel):
    vendor: VendorResponse
    tokens: TokenPairResponse
    subscription_status: str
    plan_type: str
    trial_or_plan_end_date: datetime
