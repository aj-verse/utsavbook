from collections.abc import AsyncGenerator
from urllib.parse import parse_qs, urlencode, urlparse, urlunparse

from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.orm import DeclarativeBase

from app.core.config import get_settings

settings = get_settings()


def build_async_engine_args(raw_url: str) -> tuple[str, dict]:
    """
    Normalize PostgreSQL / Neon connection strings for SQLAlchemy + asyncpg.
    Converts postgres:// / postgresql:// to postgresql+asyncpg:// and translates
    sslmode=require into asyncpg's connect_args={'ssl': 'require'}.
    """
    url = raw_url.strip()
    if url.startswith("postgres://"):
        url = "postgresql+asyncpg://" + url[len("postgres://") :]
    elif url.startswith("postgresql://"):
        url = "postgresql+asyncpg://" + url[len("postgresql://") :]

    connect_args: dict = {}
    if url.startswith("postgresql+asyncpg://"):
        parsed = urlparse(url)
        query = parse_qs(parsed.query)
        ssl_mode = (query.pop("sslmode", [""])[0] or "").lower()
        query.pop("channel_binding", None)
        if ssl_mode in ("require", "verify-ca", "verify-full") or "neon.tech" in parsed.netloc:
            connect_args["ssl"] = "require"
        clean_query = urlencode({k: v[0] for k, v in query.items()})
        url = urlunparse(parsed._replace(query=clean_query))

    return url, connect_args


_db_url, _connect_args = build_async_engine_args(settings.DATABASE_URL)

engine = create_async_engine(
    _db_url,
    echo=settings.DEBUG,
    pool_pre_ping=True,
    connect_args=_connect_args,
    future=True,
)

AsyncSessionLocal = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,
    autoflush=False,
)


class Base(DeclarativeBase):
    """Base declarative class for all SQLAlchemy ORM models."""


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Yield an async database session and ensure clean rollback on error."""
    async with AsyncSessionLocal() as session:
        try:
            yield session
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()
