import os
from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Typed application settings.

    Values are loaded in this order (later sources override earlier ones):
      1. Defaults defined on the fields below.
      2. A ``.env`` file in the current working directory.
      3. Process environment variables.

    Environment variables are matched case-insensitively, so ``DATABASE_URL``
    in ``.env`` populates ``database_url`` on this model.
    """

    database_url: str = Field(
        description="PostgreSQL connection URL (e.g. postgresql://user:pass@host:5432/db).",
    )
    openai_api_key: str = Field(
        description=(
            "API key for any OpenAI-compatible provider. Task 4 uses this to "
            "construct an AsyncOpenAI client; during Tasks 1-3 any non-empty "
            "placeholder works."
        ),
    )
    openai_base_url: str = Field(
        default="https://models.inference.ai.azure.com",
        description="Base URL for the OpenAI-compatible provider.",
    )
    openai_model: str = Field(
        default="gpt-4o-mini",
        description="Model name passed to chat.completions.create().",
    )

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


# Settings that may come from AWS Secrets Manager instead of plain env vars.
SECRET_FIELDS = ("database_url", "openai_api_key")


def load_secret_overrides() -> dict[str, str]:
    """Read secrets named by ``<FIELD>_SECRET_ID`` env vars from AWS Secrets Manager.

    Example: ``DATABASE_URL_SECRET_ID=journal/database-url``. In EKS the Pod's own
    IAM role (Pod Identity) authorizes the read, so no credential sits in the image,
    the manifest or an env var. Locally and in CI the ``*_SECRET_ID`` variables are
    unset, and plain env vars or ``.env`` are used as before.
    """
    secret_ids = {
        field: secret_id
        for field in SECRET_FIELDS
        if (secret_id := os.environ.get(f"{field.upper()}_SECRET_ID"))
    }
    if not secret_ids:
        return {}

    import boto3  # only needed when secrets come from AWS

    client = boto3.client("secretsmanager")
    values: dict[str, str] = {}
    for field, secret_id in secret_ids.items():
        value = client.get_secret_value(SecretId=secret_id)["SecretString"].strip()
        if not value:
            # Name the secret, never print its value
            raise RuntimeError(f"Secret {secret_id} for {field} is empty")
        values[field] = value
    return values


@lru_cache
def get_settings() -> Settings:
    """FastAPI dependency that returns a cached ``Settings`` instance.

    Secrets from AWS Secrets Manager (if configured) override env vars.
    Tests can override this with::

        app.dependency_overrides[get_settings] = lambda: Settings(
            database_url="...",
            openai_api_key="...",
        )
    """
    return Settings(**load_secret_overrides())  # type: ignore[call-arg]
