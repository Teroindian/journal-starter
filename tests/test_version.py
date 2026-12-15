"""Tests for the /health and /version endpoints (no database needed)."""

import pytest
from httpx import AsyncClient


@pytest.mark.no_db
async def test_health_returns_ok(test_client: AsyncClient):
    response = await test_client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


@pytest.mark.no_db
async def test_version_reports_baked_in_commit(
    test_client: AsyncClient, monkeypatch: pytest.MonkeyPatch
):
    sha = "0123456789abcdef0123456789abcdef01234567"
    monkeypatch.setenv("GIT_SHA", sha)

    response = await test_client.get("/version")

    assert response.status_code == 200
    assert response.json() == {"commit": sha}


@pytest.mark.no_db
async def test_version_defaults_to_unknown(
    test_client: AsyncClient, monkeypatch: pytest.MonkeyPatch
):
    monkeypatch.delenv("GIT_SHA", raising=False)

    response = await test_client.get("/version")

    assert response.json() == {"commit": "unknown"}
