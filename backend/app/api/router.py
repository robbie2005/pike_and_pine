"""API router aggregation. Route modules are stubs until feature phases."""

from fastapi import APIRouter

from app.api import health

api_router = APIRouter()
api_router.include_router(health.router, tags=["health"])

# Feature routers (added in later phases):
# from app.api import firms, clients, statements, transactions, merchant_rules, export, metrics
