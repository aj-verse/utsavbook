import uuid

from fastapi import Request
from fastapi.responses import JSONResponse
from jose import JWTError
from starlette.middleware.base import BaseHTTPMiddleware

from app.core.database import AsyncSessionLocal
from app.core.security import decode_token
from app.services.subscription_service import is_vendor_subscription_active

WRITE_METHODS = {"POST", "PUT", "PATCH", "DELETE"}
EXEMPT_WRITE_PREFIXES = (
    "/api/v1/auth",
    "/api/v1/subscription",
    "/health",
    "/docs",
    "/openapi.json",
)


class SubscriptionCheckMiddleware(BaseHTTPMiddleware):
    """
    Middleware enforcing active SaaS trial/subscription on all tenant write operations.
    Read (GET) endpoints and Auth/Subscription routes remain accessible so vendors can
    inspect existing records and complete Razorpay renewal.
    """

    async def dispatch(self, request: Request, call_next):
        if request.method in WRITE_METHODS:
            path = request.url.path
            if not any(path.startswith(prefix) for prefix in EXEMPT_WRITE_PREFIXES):
                auth_header = request.headers.get("Authorization", "")
                if auth_header.lower().startswith("bearer "):
                    token = auth_header.split(" ", 1)[1].strip()
                    try:
                        payload = decode_token(token, expected_type="access")
                        vendor_id = uuid.UUID(payload["sub"])
                    except (JWTError, ValueError, KeyError):
                        return await call_next(request)

                    session_factory = getattr(
                        request.app.state, "session_factory", AsyncSessionLocal
                    )
                    async with session_factory() as db:
                        is_active = await is_vendor_subscription_active(db, vendor_id)
                        await db.commit()
                    if not is_active:
                        return JSONResponse(
                            status_code=402,
                            content={
                                "success": False,
                                "error_code": "SUBSCRIPTION_EXPIRED",
                                "message": "Your 15-day free trial or subscription has expired. Please subscribe to ₹499/month or ₹4,999/year plan to continue.",
                                "details": {},
                            },
                        )

        return await call_next(request)
