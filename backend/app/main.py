"""WireBrake optional backend API.

The app is fully functional on-device; this service only provides:
  - POST /v1/check          second-opinion scoring (text is never stored
                            or logged)
  - POST /v1/link           opt-in lookup of one address on Google's Web
                            Risk lists; 503 when no key is configured.
                            The address is never stored or logged
  - GET  /v1/bundle         Ed25519-signed typology/model update manifest
                            envelope {payload, signature_b64,
                            public_key_b64, algorithm, key_id}; 503 when
                            no signing key is configured (see
                            docs/signed-bundles.md)
  - GET  /v1/bundle/model   exported ML weights JSON
  - POST /v1/alerts         family alert relay: stores ONLY family-code
                            hash, risk level, and timestamp. Message
                            content is rejected, not stored.
  - GET  /v1/alerts/{code}  list alerts for a family code
  - POST /v1/family/*       live alerts between two linked phones; no
                            names, text, or exact amounts (family.py)
  - POST /v1/counters       opt-in anonymous usage counters: enum/banded
                            fields and a calendar date only. No message
                            text, IP address, user agent, identifier, or
                            precise timestamp is stored (see counters.py).
  - GET  /v1/stats/public   aggregate counter statistics with small-cell
                            suppression (cells under 10 are omitted).

Auth: X-API-Key header on /v1/* when WIREBRAKE_API_KEYS is set
(comma-separated), EXCEPT /v1/family/* (each link has its own secret)
and the two counter endpoints above: an API key
embedded in a mobile app is extractable and proves nothing, so counters
rely on strict schema validation plus rate limiting instead. If
WIREBRAKE_API_KEYS is unset, authenticated endpoints fail closed with
503 unless WIREBRAKE_ENV=development is set explicitly (local testing
only: requests are then allowed and a warning is logged).

Rate limiting: in-memory token bucket per API key (or client IP in dev
mode): 60/min for /v1/check, 30/min for
/v1/link, 10/min for /v1/alerts, 60/min per client
for /v1/counters and /v1/stats/public. Single-process only; use a
gateway/Redis limiter for multi-instance deployments.

No IP logging: run uvicorn with --no-access-log (the Dockerfile does),
keep reverse-proxy access logs off for these routes, and note the
middleware below strips forwarding/user-agent headers before anything
downstream could record them. Client addresses are used only as a
hashed, in-memory rate-limit key and are never stored or logged.
"""

from __future__ import annotations

import base64
import binascii
import hashlib
import hmac
import json
import logging
import os
import re
import sqlite3
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from nacl.signing import SigningKey
from pydantic import BaseModel, ConfigDict, Field, field_validator

from .counters import CounterEvent, default_db_path, public_stats, record_event
from .engine import (
    ENGINE_VERSION,
    SIGNAL_TYPES,
    TYPOLOGIES,
    TfidfLogisticScorer,
    check_text,
)
from .family import router as family_router

logger = logging.getLogger("wirebrake.backend")
# Deliberately no request-body logging anywhere in this service.

API_VERSION = "4.0.0"
MAX_TEXT_LEN = 20000
FAMILY_CODE_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9-]{5,63}$")

_BACKEND_DIR = Path(__file__).resolve().parent.parent
_REPO_DIR = _BACKEND_DIR.parent
MODEL_PATH = Path(os.environ.get(
    "WIREBRAKE_MODEL_PATH", _REPO_DIR / "data" / "model_weights.json"))
DB_PATH = Path(os.environ.get(
    "WIREBRAKE_DB_PATH", _BACKEND_DIR / "alerts.db"))
COUNTERS_DB_PATH = default_db_path()
BUNDLE_RELEASED_AT = os.environ.get(
    "WIREBRAKE_BUNDLE_RELEASED_AT", "2026-12-16T00:00:00Z")

_scorer = TfidfLogisticScorer.from_file(MODEL_PATH)
if _scorer is None:
    logger.warning("model weights not found at %s; /v1/check runs rules-only",
                   MODEL_PATH)


# --------------------------------------------------------------------- auth

def _configured_keys() -> list[str]:
    raw = os.environ.get("WIREBRAKE_API_KEYS", "")
    return [k.strip() for k in raw.split(",") if k.strip()]


def _is_development() -> bool:
    """True only when the operator explicitly opts into development mode.

    Production is the default: a server started without API keys must
    fail closed, not silently run open to the internet.
    """
    return os.environ.get("WIREBRAKE_ENV", "production").strip().lower() in (
        "development", "dev", "test")


def require_api_key(request: Request) -> str:
    keys = _configured_keys()
    if not keys:
        if _is_development():
            logger.warning(
                "WIREBRAKE_API_KEYS unset in development mode: "
                "/v1/* is unauthenticated")
            return "dev-mode"
        logger.error(
            "WIREBRAKE_API_KEYS unset outside development mode; refusing "
            "authenticated endpoints (set WIREBRAKE_ENV=development for "
            "local testing)")
        raise HTTPException(status_code=503,
                            detail="server authentication is not configured")
    presented = request.headers.get("x-api-key", "")
    for key in keys:
        if hmac.compare_digest(presented, key):
            return key
    raise HTTPException(status_code=401, detail="invalid or missing API key")


# -------------------------------------------------------------- rate limiting

class TokenBucket:
    """Simple in-memory token bucket, one bucket per (scope, identity)."""

    def __init__(self, capacity: float, refill_per_second: float):
        self.capacity = capacity
        self.refill = refill_per_second
        self._buckets: dict[str, tuple[float, float]] = {}
        self._lock = threading.Lock()

    def allow(self, identity: str) -> bool:
        now = time.monotonic()
        with self._lock:
            if len(self._buckets) > 8192:
                # Bound memory: forget identities idle for over an hour
                # (their buckets have long since refilled anyway).
                self._buckets = {
                    k: v for k, v in self._buckets.items()
                    if now - v[1] <= 3600}
            tokens, last = self._buckets.get(identity, (self.capacity, now))
            tokens = min(self.capacity, tokens + (now - last) * self.refill)
            if tokens >= 1.0:
                self._buckets[identity] = (tokens - 1.0, now)
                return True
            self._buckets[identity] = (tokens, now)
            return False


_LIMITERS = {
    "check": TokenBucket(capacity=60, refill_per_second=60 / 60),
    "link": TokenBucket(capacity=30, refill_per_second=30 / 60),
    "alerts": TokenBucket(capacity=10, refill_per_second=10 / 60),
    "counters": TokenBucket(capacity=60, refill_per_second=60 / 60),
    "stats": TokenBucket(capacity=60, refill_per_second=60 / 60),
}


def rate_limit(scope: str):
    def dependency(request: Request, identity: str = Depends(require_api_key)):
        who = identity if identity != "dev-mode" else (
            request.client.host if request.client else "unknown")
        if not _LIMITERS[scope].allow(f"{scope}:{who}"):
            raise HTTPException(status_code=429,
                                detail="rate limit exceeded; slow down")
        return identity
    return dependency


def public_rate_limit(scope: str):
    """Rate limit for the unauthenticated counter endpoints.

    The client address is hashed and held only in the in-memory bucket
    table — never stored, never logged. Forwarding headers are stripped
    by middleware and never trusted here, so the limit keys on the
    direct peer; behind a reverse proxy, enforce per-client limits at
    the proxy as well (without logging addresses).
    """
    def dependency(request: Request):
        host = request.client.host if request.client else "unknown"
        who = hashlib.sha256(host.encode("utf-8")).hexdigest()[:16]
        if not _LIMITERS[scope].allow(f"{scope}:{who}"):
            raise HTTPException(status_code=429,
                                detail="rate limit exceeded; slow down")
    return dependency


# ------------------------------------------------------------------- alerts

def _db() -> sqlite3.Connection:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.execute(
        "CREATE TABLE IF NOT EXISTS alerts ("
        " family_code_hash TEXT NOT NULL,"
        " risk_level TEXT NOT NULL,"
        " timestamp TEXT NOT NULL,"
        " received_at TEXT NOT NULL)")
    return conn


def _hash_family_code(code: str) -> str:
    """Stored form of a family code (a shared secret between relatives).

    With WIREBRAKE_FAMILY_CODE_PEPPER set (recommended; a long random
    server secret kept outside the database), this is HMAC-SHA256, so a
    stolen database alone cannot be brute-forced: family codes are short
    enough that a plain unsalted hash could be reversed by guessing.
    Without a pepper it falls back to plain SHA-256, the original
    behaviour, so existing deployments keep reading their rows.
    """
    pepper = os.environ.get("WIREBRAKE_FAMILY_CODE_PEPPER", "")
    if pepper:
        return hmac.new(pepper.encode("utf-8"), code.encode("utf-8"),
                        hashlib.sha256).hexdigest()
    return hashlib.sha256(code.encode("utf-8")).hexdigest()


# -------------------------------------------------------------------- models

class CheckRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    text: str = Field(min_length=1, max_length=MAX_TEXT_LEN)
    amount_usd: float | None = Field(default=None, ge=0, le=10_000_000)


class LinkRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    url: str = Field(min_length=4, max_length=2048)

    @field_validator("url")
    @classmethod
    def _web_address(cls, v: str) -> str:
        parts = urllib.parse.urlsplit(v)
        if parts.scheme not in ("http", "https") or not parts.hostname:
            raise ValueError("url must be an http or https address")
        # The app already drops these; make sure here too, because they
        # can hold names, emails, or one-time codes.
        return urllib.parse.urlunsplit(
            (parts.scheme, parts.netloc, parts.path, "", ""))


class AlertRequest(BaseModel):
    # extra="forbid": any message-content field is rejected outright.
    model_config = ConfigDict(extra="forbid")
    family_code: str
    risk_level: str
    timestamp: str

    @field_validator("family_code")
    @classmethod
    def _code_format(cls, v: str) -> str:
        if not FAMILY_CODE_RE.match(v):
            raise ValueError(
                "family_code must be 6-64 chars, alphanumeric or hyphen")
        return v

    @field_validator("risk_level")
    @classmethod
    def _level(cls, v: str) -> str:
        if v not in ("low", "suspicious", "danger"):
            raise ValueError("risk_level must be low, suspicious, or danger")
        return v

    @field_validator("timestamp")
    @classmethod
    def _ts(cls, v: str) -> str:
        try:
            datetime.fromisoformat(v.replace("Z", "+00:00"))
        except ValueError:
            raise ValueError("timestamp must be ISO 8601") from None
        return v


# ----------------------------------------------------------------------- app

app = FastAPI(title="WireBrake API", version=API_VERSION)

_cors_origins = [o.strip() for o in os.environ.get(
    "WIREBRAKE_CORS_ORIGINS", "").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,  # empty by default: no browser origins
    allow_methods=["GET", "POST"],
    allow_headers=["X-API-Key", "Content-Type"],
)


class StripIdentifyingHeadersMiddleware:
    """Remove headers that could identify a client before routing.

    Nothing in this service needs forwarding or user-agent headers;
    stripping them means no downstream code, error reporter, or log
    formatter can record them by accident. Pair with uvicorn
    --no-access-log and proxy access logs off (see README).
    """

    _STRIP = {b"x-forwarded-for", b"x-real-ip", b"forwarded",
              b"user-agent"}

    def __init__(self, asgi_app):
        self.asgi_app = asgi_app

    async def __call__(self, scope, receive, send):
        if scope.get("type") == "http":
            scope = dict(scope)
            scope["headers"] = [
                (name, value) for name, value in scope.get("headers", [])
                if name.lower() not in self._STRIP]
        await self.asgi_app(scope, receive, send)


MAX_BODY_BYTES = 64 * 1024  # largest valid body is a 20,000-char check


class BodySizeLimitMiddleware:
    """Reject request bodies over MAX_BODY_BYTES before they are parsed.

    Pydantic's max_length only runs after the whole body has been read
    and decoded, so without this a client could make the server buffer
    and parse arbitrarily large JSON. Checks Content-Length up front and
    also counts streamed (chunked) bytes.
    """

    def __init__(self, asgi_app, max_bytes: int = MAX_BODY_BYTES):
        self.asgi_app = asgi_app
        self.max_bytes = max_bytes

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http":
            await self.asgi_app(scope, receive, send)
            return
        for name, value in scope.get("headers", []):
            if name.lower() == b"content-length":
                try:
                    too_big = int(value) > self.max_bytes
                except ValueError:
                    too_big = True
                if too_big:
                    await _send_json(send, 413,
                                     {"detail": "request body too large"})
                    return
        received = 0

        async def limited_receive():
            nonlocal received
            message = await receive()
            if message.get("type") == "http.request":
                received += len(message.get("body", b""))
                if received > self.max_bytes:
                    raise _BodyTooLarge()
            return message

        try:
            await self.asgi_app(scope, limited_receive, send)
        except _BodyTooLarge:
            await _send_json(send, 413, {"detail": "request body too large"})


class _BodyTooLarge(Exception):
    pass


async def _send_json(send, status: int, body: dict) -> None:
    payload = json.dumps(body).encode("utf-8")
    await send({"type": "http.response.start", "status": status,
                "headers": [(b"content-type", b"application/json"),
                            (b"content-length", str(len(payload)).encode())]})
    await send({"type": "http.response.body", "body": payload})


class SecurityHeadersMiddleware:
    """API responses are never cached and never sniffed or framed."""

    _HEADERS = [
        (b"x-content-type-options", b"nosniff"),
        (b"cache-control", b"no-store"),
        (b"referrer-policy", b"no-referrer"),
        (b"x-frame-options", b"DENY"),
        (b"content-security-policy", b"default-src 'none'"),
    ]

    def __init__(self, asgi_app):
        self.asgi_app = asgi_app

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http":
            await self.asgi_app(scope, receive, send)
            return

        async def send_with_headers(message):
            if message.get("type") == "http.response.start":
                existing = {name.lower() for name, _ in
                            message.get("headers", [])}
                message = dict(message)
                message["headers"] = list(message.get("headers", [])) + [
                    (name, value) for name, value in self._HEADERS
                    if name not in existing]
            await send(message)

        await self.asgi_app(scope, receive, send_with_headers)


app.add_middleware(StripIdentifyingHeadersMiddleware)
app.add_middleware(BodySizeLimitMiddleware)
app.add_middleware(SecurityHeadersMiddleware)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(request: Request,
                                   exc: RequestValidationError):
    # FastAPI's default 422 body echoes the submitted input back. Never
    # echo request content: report only where and why validation failed.
    detail = [
        {"loc": list(err.get("loc", ())), "msg": err.get("msg", ""),
         "type": err.get("type", "")}
        for err in exc.errors()
    ]
    return JSONResponse(status_code=422, content={"detail": detail})


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "version": API_VERSION}


@app.post("/v1/check", dependencies=[Depends(rate_limit("check"))])
def check(payload: CheckRequest) -> dict:
    result = check_text(payload.text, amount_usd=payload.amount_usd,
                        scorer=_scorer)
    return {
        "score": result.score,
        "level": result.level,
        "signals": [
            {"type": s.type, "evidence": s.evidence,
             "explanation": s.explanation}
            for s in result.signals
        ],
        "typologies": result.typologies,
        "headline": result.headline,
        "next_step": result.next_step,
    }


WEB_RISK_URL = "https://webrisk.googleapis.com/v1/uris:search"
_THREATS = ("SOCIAL_ENGINEERING", "MALWARE", "UNWANTED_SOFTWARE")


def _web_risk_threats(url: str, key: str) -> list[str]:
    """Threat types Google lists for [url]. This server never opens it."""
    query = urllib.parse.urlencode(
        [("threatTypes", t) for t in _THREATS] + [("uri", url)])
    # The key goes in a header so it cannot end up in a URL log.
    request = urllib.request.Request(
        f"{WEB_RISK_URL}?{query}", headers={"X-Goog-Api-Key": key})
    with urllib.request.urlopen(request, timeout=8) as response:
        body = json.loads(response.read(64 * 1024))
    return list((body.get("threat") or {}).get("threatTypes") or [])


@app.post("/v1/link", dependencies=[Depends(rate_limit("link"))])
def link(payload: LinkRequest) -> dict:
    key = os.environ.get("WIREBRAKE_WEB_RISK_KEY", "").strip()
    if not key:
        raise HTTPException(status_code=503,
                            detail="link lookup is not configured")
    try:
        threats = _web_risk_threats(payload.url, key)
    except (urllib.error.URLError, TimeoutError, ValueError):
        # No detail: an error message could repeat the address.
        raise HTTPException(status_code=502,
                            detail="link lookup is unavailable") from None
    # "listed: false" means not on the list, never "safe".
    return {"listed": bool(threats), "threats": threats}


def _model_sha256() -> str | None:
    if not MODEL_PATH.is_file():
        return None
    return hashlib.sha256(MODEL_PATH.read_bytes()).hexdigest()


# ------------------------------------------------------- signed bundle
# The manifest payload is signed with Ed25519 (PyNaCl) over its canonical
# JSON encoding: keys sorted recursively, compact separators, UTF-8,
# non-ASCII unescaped. The app pins the public key and rejects unsigned,
# tampered, or unpinned-key bundles before applying any update
# (docs/signed-bundles.md). Payload values are restricted to strings,
# integers, booleans, null, arrays, and objects -- no floats, whose JSON
# rendering is not portable enough for canonical re-serialization.

_dev_signing_key: SigningKey | None = None


def canonical_json_bytes(value) -> bytes:
    """Canonical JSON encoding that is signed / verified."""
    return json.dumps(value, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=False).encode("utf-8")


def _bundle_key_id(public_key: bytes) -> str:
    configured = os.environ.get("WIREBRAKE_BUNDLE_KEY_ID", "").strip()
    if configured:
        return configured
    return "ed25519-" + hashlib.sha256(public_key).hexdigest()[:16]


def _bundle_signing_key() -> tuple[SigningKey, str]:
    """Resolve the bundle signing key, or raise 503 (fail closed).

    WIREBRAKE_BUNDLE_SIGNING_KEY is the base64-encoded 32-byte Ed25519
    seed; it comes from the environment / secret store only and is never
    committed. If it is unset the bundle endpoint returns 503 -- it never
    serves an unsigned bundle the app would have to trust -- unless
    WIREBRAKE_ALLOW_DEV_KEY=1, which signs with an ephemeral per-process
    key for local development only (its public key is not pinned in any
    shipped app, so production apps reject those bundles).
    """
    global _dev_signing_key
    raw = os.environ.get("WIREBRAKE_BUNDLE_SIGNING_KEY", "").strip()
    if raw:
        try:
            seed = base64.b64decode(raw, validate=True)
        except (binascii.Error, ValueError):
            seed = b""
        if len(seed) != 32:
            logger.error(
                "WIREBRAKE_BUNDLE_SIGNING_KEY is not a base64 32-byte "
                "seed; /v1/bundle is unavailable")
            raise HTTPException(
                status_code=503,
                detail="bundle signing key is misconfigured")
        key = SigningKey(seed)
        return key, _bundle_key_id(bytes(key.verify_key))
    if os.environ.get("WIREBRAKE_ALLOW_DEV_KEY", "").strip() == "1":
        if _dev_signing_key is None:
            _dev_signing_key = SigningKey.generate()
            logger.warning(
                "WIREBRAKE_ALLOW_DEV_KEY=1: signing bundles with an "
                "ephemeral dev key; shipped apps will reject them")
        return _dev_signing_key, "dev-ephemeral"
    raise HTTPException(
        status_code=503,
        detail="bundle signing is not configured on this server")


@app.get("/v1/bundle", dependencies=[Depends(require_api_key)])
def bundle() -> dict:
    signing_key, key_id = _bundle_signing_key()
    payload = {
        "version": API_VERSION,
        "engine_version": ENGINE_VERSION,
        "typologies": TYPOLOGIES,
        "signal_types": [
            {"id": sid, "name": meta["name"],
             "explanation": meta["explanation"]}
            for sid, meta in SIGNAL_TYPES.items()
        ],
        "model": {
            "version": _scorer.version if _scorer else None,
            "sha256": _model_sha256(),
            "url": "/v1/bundle/model",
        },
        "released_at": BUNDLE_RELEASED_AT,
    }
    # Corruption check over the manifest core; the signature below (over
    # the whole payload, including this digest and the model sha256) is
    # what protects against a malicious or compromised server.
    payload["bundle_sha256"] = hashlib.sha256(
        canonical_json_bytes(payload)).hexdigest()
    signature = signing_key.sign(canonical_json_bytes(payload)).signature
    return {
        "payload": payload,
        "signature_b64": base64.b64encode(signature).decode("ascii"),
        "public_key_b64": base64.b64encode(
            bytes(signing_key.verify_key)).decode("ascii"),
        "algorithm": "ed25519",
        "key_id": key_id,
    }


@app.get("/v1/bundle/model", dependencies=[Depends(require_api_key)])
def bundle_model():
    if not MODEL_PATH.is_file():
        raise HTTPException(
            status_code=404,
            detail="model weights not available on this server")
    return JSONResponse(
        content=json.loads(MODEL_PATH.read_text(encoding="utf-8")))


@app.post("/v1/alerts", dependencies=[Depends(rate_limit("alerts"))],
          status_code=201)
def create_alert(payload: AlertRequest) -> dict:
    received_at = datetime.now(timezone.utc).isoformat()
    with _db() as conn:
        conn.execute(
            "INSERT INTO alerts VALUES (?, ?, ?, ?)",
            (_hash_family_code(payload.family_code), payload.risk_level,
             payload.timestamp, received_at))
    return {"stored": True, "risk_level": payload.risk_level,
            "timestamp": payload.timestamp}


@app.get("/v1/alerts/{family_code}",
         dependencies=[Depends(rate_limit("alerts"))])
def list_alerts(family_code: str) -> dict:
    if not FAMILY_CODE_RE.match(family_code):
        raise HTTPException(status_code=422, detail="invalid family_code")
    with _db() as conn:
        rows = conn.execute(
            "SELECT risk_level, timestamp, received_at FROM alerts"
            " WHERE family_code_hash = ? ORDER BY received_at",
            (_hash_family_code(family_code),)).fetchall()
    return {
        "alerts": [
            {"risk_level": r[0], "timestamp": r[1], "received_at": r[2]}
            for r in rows
        ]
    }


app.include_router(family_router)


# ------------------------------------------------------------------ counters
# Public by design (no API key): a key shipped inside the app would be
# extractable and would falsely imply the events are authenticated.
# Protection is the strict enum/banded schema in counters.py plus the
# per-client rate limit. Only the validated event fields are stored.

@app.post("/v1/counters",
          dependencies=[Depends(public_rate_limit("counters"))],
          status_code=201)
def create_counter(payload: CounterEvent) -> dict:
    record_event(COUNTERS_DB_PATH, payload)
    return {"stored": True}


@app.get("/v1/stats/public",
         dependencies=[Depends(public_rate_limit("stats"))])
def stats_public() -> dict:
    return public_stats(COUNTERS_DB_PATH)
