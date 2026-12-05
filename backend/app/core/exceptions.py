from typing import Any, Dict, Optional

from fastapi import HTTPException, Request, status
from fastapi.responses import JSONResponse


class AppException(HTTPException):
    """Structured application HTTP exception with machine-readable error code."""

    def __init__(
        self,
        status_code: int,
        error_code: str,
        message: str,
        details: Optional[Dict[str, Any]] = None,
    ) -> None:
        self.error_code = error_code
        self.message = message
        self.details = details or {}
        super().__init__(
            status_code=status_code,
            detail={
                "error_code": error_code,
                "message": message,
                "details": self.details,
            },
        )


class SubscriptionExpiredException(AppException):
    def __init__(self, message: str = "Your trial or subscription has expired. Please renew to continue.") -> None:
        super().__init__(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            error_code="SUBSCRIPTION_EXPIRED",
            message=message,
        )


class InsufficientStockException(AppException):
    def __init__(self, message: str, shortages: list[dict[str, Any]]) -> None:
        super().__init__(
            status_code=status.HTTP_409_CONFLICT,
            error_code="INSUFFICIENT_STOCK",
            message=message,
            details={"shortages": shortages},
        )


async def app_exception_handler(_: Request, exc: AppException) -> JSONResponse:
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "success": False,
            "error_code": exc.error_code,
            "message": exc.message,
            "details": exc.details,
        },
    )
