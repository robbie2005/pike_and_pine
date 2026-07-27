"""Application settings loaded from environment variables."""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    # App
    app_name: str = "Pike & Pine API"
    app_env: str = "development"  # development | staging | production
    debug: bool = True
    api_prefix: str = "/api/v1"
    cors_origins: str = "http://localhost:3000"

    # Database (local Docker or Supabase connection string)
    database_url: str = "postgresql+psycopg://postgres:postgres@localhost:5432/pike_and_pine"

    # Supabase (storage + optional identity later)
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    supabase_storage_bucket: str = "statements"

    # Anthropic
    anthropic_api_key: str = ""
    anthropic_model: str = "claude-sonnet-4-20250514"
    categorization_prompt_version: str = "categorization_v1"
    pipeline_version: str = "2026-07-27"
    categorization_batch_size: int = 100

    # Confidence thresholds
    confidence_auto_approve: float = 0.95
    confidence_needs_review: float = 0.80

    # Simple auth placeholder (replace with real auth in Phase 1 feature work)
    # For local scaffold only — do not use in production.
    dev_api_token: str = "dev-local-token"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
