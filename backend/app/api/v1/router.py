from fastapi import APIRouter

from app.api.v1 import auth, bookings, dashboard, inventory, subscription

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(subscription.router)
api_router.include_router(inventory.router)
api_router.include_router(bookings.router)
api_router.include_router(dashboard.router)
