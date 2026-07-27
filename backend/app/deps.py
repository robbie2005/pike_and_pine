"""Shared FastAPI dependencies. Auth will be filled in during Phase 1 feature work."""

from collections.abc import Generator

from sqlalchemy.orm import Session

from app.db.session import get_db

# Re-export for routers: from app.deps import get_db
__all__ = ["get_db", "DbSession"]

DbSession = Generator[Session, None, None]
