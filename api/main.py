import logging
import os
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, Response

from api.config import get_settings
from api.routers.journal_router import router as journal_router

# TODO (Task 1): Configure logging here.
# Reference: https://docs.python.org/3/howto/logging.html
# Steps:
#   1. `import logging` at the top of this file.
#   2. Call `logging.basicConfig(level=logging.INFO, format="...")`.
#   3. Log an INFO message on startup (e.g. "Journal API starting up").

# --- Task 1 solution ---
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
)

logger = logging.getLogger(__name__)
logger.info("Journal API starting up")
# --- end Task 1 solution ---


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    """Load settings once at startup (in EKS: secrets from AWS Secrets Manager).

    A missing secret or permission then fails the Pod at startup, so the rollout
    fails and the deploy job rolls back, instead of the first request failing.
    """
    get_settings()
    logger.info("Settings loaded")
    yield


app = FastAPI(
    title="Journal API",
    description="A simple journal API for tracking daily work, struggles, and intentions",
    lifespan=lifespan,
)

# HSTS: browsers that saw this header use only HTTPS for this host for one year.
HSTS_HEADER_VALUE = "max-age=31536000"


@app.middleware("http")
async def add_hsts_header(
    request: Request, call_next: Callable[[Request], Awaitable[Response]]
) -> Response:
    """Send Strict-Transport-Security on HTTPS responses only.

    TLS ends at the ALB, which forwards plain HTTP to the Pod and adds
    X-Forwarded-Proto: https. Browsers ignore HSTS sent over plain HTTP.
    """
    response = await call_next(request)
    if request.url.scheme == "https" or request.headers.get("x-forwarded-proto") == "https":
        response.headers["Strict-Transport-Security"] = HSTS_HEADER_VALUE
    return response


app.include_router(journal_router)


@app.get("/health")
async def health() -> dict[str, str]:
    """Liveness/readiness probe target. Does not touch the database."""
    return {"status": "ok"}


@app.get("/version")
async def version() -> dict[str, str]:
    """Report the commit this image was built from.

    GIT_SHA is baked into the image at build time (Dockerfile ARG), so an old
    Pod still reports its own old commit instead of the latest one on GitHub.
    """
    return {"commit": os.environ.get("GIT_SHA", "unknown")}
