"""Tests for HSTS and loading secrets from AWS Secrets Manager (no database needed)."""

import pytest
from httpx import AsyncClient

from api import config


@pytest.mark.no_db
async def test_hsts_sent_behind_https_load_balancer(test_client: AsyncClient):
    response = await test_client.get("/version", headers={"X-Forwarded-Proto": "https"})

    assert response.status_code == 200
    assert response.headers["strict-transport-security"] == "max-age=31536000"


@pytest.mark.no_db
async def test_hsts_not_sent_over_plain_http(test_client: AsyncClient):
    response = await test_client.get("/version")

    assert "strict-transport-security" not in response.headers


class FakeSecretsManager:
    """Stands in for boto3's Secrets Manager client."""

    def __init__(self, store: dict[str, str]):
        self.store = store
        self.requested: list[str] = []

    def get_secret_value(self, **kwargs: str) -> dict[str, str]:
        secret_id = kwargs["SecretId"]
        self.requested.append(secret_id)
        return {"SecretString": self.store[secret_id]}


@pytest.fixture
def fake_secrets(monkeypatch: pytest.MonkeyPatch) -> FakeSecretsManager:
    fake = FakeSecretsManager(
        {
            "journal/database-url": "postgresql://journal_app:pw@db:5432/career_journal",
            "journal/openai-api-key": "sk-test\n",
        }
    )
    monkeypatch.setattr("boto3.client", lambda service: fake)
    return fake


@pytest.mark.no_db
def test_no_secret_ids_means_plain_env_vars(
    monkeypatch: pytest.MonkeyPatch, fake_secrets: FakeSecretsManager
):
    monkeypatch.delenv("DATABASE_URL_SECRET_ID", raising=False)
    monkeypatch.delenv("OPENAI_API_KEY_SECRET_ID", raising=False)

    assert config.load_secret_overrides() == {}
    assert fake_secrets.requested == []


@pytest.mark.no_db
def test_secrets_manager_values_override_env_vars(
    monkeypatch: pytest.MonkeyPatch, fake_secrets: FakeSecretsManager
):
    monkeypatch.setenv("DATABASE_URL", "postgresql://old:old@localhost:5432/x")
    monkeypatch.setenv("DATABASE_URL_SECRET_ID", "journal/database-url")
    monkeypatch.setenv("OPENAI_API_KEY_SECRET_ID", "journal/openai-api-key")

    settings = config.Settings(**config.load_secret_overrides())

    assert settings.database_url == "postgresql://journal_app:pw@db:5432/career_journal"
    assert settings.openai_api_key == "sk-test"
    assert fake_secrets.requested == ["journal/database-url", "journal/openai-api-key"]


@pytest.mark.no_db
def test_empty_secret_fails_without_leaking(
    monkeypatch: pytest.MonkeyPatch, fake_secrets: FakeSecretsManager
):
    fake_secrets.store["journal/openai-api-key"] = "  "
    monkeypatch.delenv("DATABASE_URL_SECRET_ID", raising=False)
    monkeypatch.setenv("OPENAI_API_KEY_SECRET_ID", "journal/openai-api-key")

    with pytest.raises(RuntimeError, match="journal/openai-api-key for openai_api_key is empty"):
        config.load_secret_overrides()
