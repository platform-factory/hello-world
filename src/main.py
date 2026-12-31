"""Hello World: the smallest web service that the platform can run."""

import logging

from fastapi import FastAPI
from fastapi.responses import PlainTextResponse

logging.basicConfig(level=logging.INFO)
log = logging.getLogger("hello-world")
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/", response_class=PlainTextResponse)
def greeting() -> str:
    log.info("Serving the greeting")
    # The container check and the live cluster test both expect this exact text.
    return "Hello, World!"


@app.get("/healthz", response_class=PlainTextResponse)
def health() -> str:
    return "Healthy"
