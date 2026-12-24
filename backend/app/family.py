"""Live family alerts: a small relay between two linked phones.

What the server can see: two random phone ids, that one of them sent
"help", "stop" and so on, a coarse amount band, a way of paying, and the
time. No names, phone numbers, message text, or exact amounts: unknown
fields are rejected. The phones sign every event with a secret the server
never receives, so a server cannot invent an alert or a reply.

- The link is found by `channel`, a hash the phones derive from their
  shared secret. It travels in the request body, never in a URL that a
  proxy might log, and is stored as an HMAC when a pepper is set.
- A link holds two phones. A leaked code cannot add a third.
- Events are deleted after 7 days, unused links after 180.
- Push (Firebase) is optional. It carries no content: it only wakes the
  phone, which then fetches and checks the events itself.
"""

from __future__ import annotations

import base64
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
from contextlib import closing
from pathlib import Path

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict, Field, field_validator

logger = logging.getLogger("wirebrake.family")

ALERTS = ("help", "about_to_pay", "paid", "test")
ANSWERS = ("got", "stop", "calling")
KINDS = ("linked", *ALERTS, *ANSWERS)
BANDS = ("under_500", "500_5000", "5000_50000", "over_50000", "unknown")
RAILS = ("wire", "gift_card", "crypto", "crypto_atm", "cash_courier",
         "overnight_mail", "credit_card", "check", "p2p", "other", "unknown")

EVENT_DAYS = 7
LINK_DAYS = 180
MAX_EVENTS = 200
MAX_LINKS = 50_000
_DAY = 86_400

_HEX64 = re.compile(r"[0-9a-f]{64}")
_HEX32 = re.compile(r"[0-9a-f]{32}")


def _db_path() -> Path:
    return Path(os.environ.get(
        "WIREBRAKE_FAMILY_DB_PATH",
        str(Path(__file__).resolve().parents[1] / "family.db")))


def _db() -> sqlite3.Connection:
    path = _db_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(path, timeout=10)
    conn.execute(
        "CREATE TABLE IF NOT EXISTS phones (channel TEXT NOT NULL,"
        " phone TEXT NOT NULL, token TEXT, seen_at INTEGER NOT NULL,"
        " PRIMARY KEY (channel, phone))")
    conn.execute(
        "CREATE TABLE IF NOT EXISTS events ("
        " seq INTEGER PRIMARY KEY AUTOINCREMENT, channel TEXT NOT NULL,"
        " id TEXT NOT NULL, body TEXT NOT NULL,"
        " received_at INTEGER NOT NULL, UNIQUE (channel, id))")
    conn.execute(
        "CREATE TABLE IF NOT EXISTS ended (channel TEXT PRIMARY KEY,"
        " at INTEGER NOT NULL)")
    return conn


def _stored_channel(channel: str) -> str:
    pepper = os.environ.get("WIREBRAKE_FAMILY_CODE_PEPPER", "")
    return hmac.new(pepper.encode(), channel.encode(),
                    hashlib.sha256).hexdigest()


# ---------------------------------------------------------------- requests

class _Strict(BaseModel):
    model_config = ConfigDict(extra="forbid")


def _match(pattern: re.Pattern[str], value: str) -> str:
    if not pattern.fullmatch(value):
        raise ValueError("wrong format")
    return value


class _FromPhone(_Strict):
    channel: str
    phone: str

    @field_validator("channel")
    @classmethod
    def _channel(cls, v: str) -> str:
        return _match(_HEX64, v)

    @field_validator("phone")
    @classmethod
    def _phone(cls, v: str) -> str:
        return _match(_HEX32, v)


class JoinRequest(_FromPhone):
    # A push token is an address for this app on this phone, nothing more.
    push_token: str | None = Field(default=None, min_length=20,
                                   max_length=4096)


class Event(_Strict):
    id: str
    kind: str
    re: str = ""
    band: str = "unknown"
    rail: str = "unknown"
    at: int = Field(ge=1_700_000_000, le=9_999_999_999)
    phone: str
    mac: str

    @field_validator("id", "phone")
    @classmethod
    def _id(cls, v: str) -> str:
        return _match(_HEX32, v)

    @field_validator("re")
    @classmethod
    def _re(cls, v: str) -> str:
        return v if v == "" else _match(_HEX32, v)

    @field_validator("mac")
    @classmethod
    def _mac(cls, v: str) -> str:
        return _match(_HEX64, v)

    @field_validator("kind")
    @classmethod
    def _kind(cls, v: str) -> str:
        if v not in KINDS:
            raise ValueError("unknown kind")
        return v

    @field_validator("band")
    @classmethod
    def _band(cls, v: str) -> str:
        if v not in BANDS:
            raise ValueError("unknown band")
        return v

    @field_validator("rail")
    @classmethod
    def _rail(cls, v: str) -> str:
        if v not in RAILS:
            raise ValueError("unknown rail")
        return v


class SendRequest(_FromPhone):
    event: Event


class PollRequest(_FromPhone):
    after: int = Field(default=0, ge=0)


# ------------------------------------------------------------------ limits
# By link, not by address: behind a proxy every phone has the same address,
# and WireBrake does not record addresses.

class _Limiter:
    def __init__(self, per_minute: int) -> None:
        self.per_minute = per_minute
        self._hits: dict[str, tuple[float, float]] = {}
        self._lock = threading.Lock()

    def check(self, key: str) -> None:
        now = time.monotonic()
        with self._lock:
            tokens, last = self._hits.get(key, (self.per_minute, now))
            tokens = min(self.per_minute,
                         tokens + (now - last) * self.per_minute / 60)
            if tokens < 1:
                raise HTTPException(status_code=429, detail="slow down")
            self._hits[key] = (tokens - 1, now)
            if len(self._hits) > 100_000:
                self._hits.clear()


_per_link = _Limiter(90)
_new_links = _Limiter(60)  # for the whole server


# ------------------------------------------------------------------- store

def _refuse_ended(conn: sqlite3.Connection, channel: str) -> None:
    if conn.execute("SELECT 1 FROM ended WHERE channel = ?",
                    (channel,)).fetchone():
        raise HTTPException(status_code=410, detail="this link has ended")


def _require_phone(conn: sqlite3.Connection, channel: str,
                   phone: str) -> None:
    _refuse_ended(conn, channel)
    row = conn.execute(
        "UPDATE phones SET seen_at = ? WHERE channel = ? AND phone = ?",
        (int(time.time()), channel, phone))
    if row.rowcount == 0:
        # Same answer for "no such link" and "not your link". A phone that
        # was linked joins again, so a lost database repairs itself.
        raise HTTPException(status_code=404, detail="no such link")


def _clean(conn: sqlite3.Connection) -> None:
    now = int(time.time())
    conn.execute("DELETE FROM events WHERE received_at < ?",
                 (now - EVENT_DAYS * _DAY,))
    conn.execute(
        "DELETE FROM phones WHERE channel IN (SELECT channel FROM phones"
        " GROUP BY channel HAVING MAX(seen_at) < ?)",
        (now - LINK_DAYS * _DAY,))
    conn.execute("DELETE FROM ended WHERE at < ?",
                 (now - LINK_DAYS * _DAY,))


router = APIRouter(prefix="/v1/family")


@router.post("/join")
def join(request: JoinRequest) -> dict:
    """Adds this phone to a link, or updates its push address."""
    _per_link.check(request.channel)
    channel = _stored_channel(request.channel)
    with closing(_db()) as conn, conn:
        conn.execute("BEGIN IMMEDIATE")
        _clean(conn)
        _refuse_ended(conn, channel)
        phones = [r[0] for r in conn.execute(
            "SELECT phone FROM phones WHERE channel = ?", (channel,))]
        if request.phone not in phones:
            if len(phones) >= 2:
                raise HTTPException(status_code=409,
                                    detail="this link already has two phones")
            _new_links.check("all")
            total = conn.execute("SELECT COUNT(*) FROM phones").fetchone()[0]
            if total >= MAX_LINKS * 2:
                raise HTTPException(status_code=503, detail="server is full")
        conn.execute(
            "INSERT INTO phones VALUES (?, ?, ?, ?)"
            " ON CONFLICT (channel, phone) DO UPDATE SET"
            " token = excluded.token, seen_at = excluded.seen_at",
            (channel, request.phone, request.push_token, int(time.time())))
        others = [p for p in phones if p != request.phone]
    return {"phones": len(others) + 1}


@router.post("/send", status_code=201)
def send(request: SendRequest) -> dict:
    _per_link.check(request.channel)
    if request.event.phone != request.phone:
        raise HTTPException(status_code=422, detail="phone does not match")
    channel = _stored_channel(request.channel)
    body = json.dumps(request.event.model_dump(), separators=(",", ":"))
    with closing(_db()) as conn, conn:
        _require_phone(conn, channel, request.phone)
        added = conn.execute(
            "INSERT OR IGNORE INTO events (channel, id, body, received_at)"
            " VALUES (?, ?, ?, ?)",
            (channel, request.event.id, body, int(time.time()))).rowcount
        conn.execute(
            "DELETE FROM events WHERE channel = ? AND seq NOT IN"
            " (SELECT seq FROM events WHERE channel = ?"
            "  ORDER BY seq DESC LIMIT ?)", (channel, channel, MAX_EVENTS))
        tokens = [r[0] for r in conn.execute(
            "SELECT token FROM phones WHERE channel = ? AND phone != ?"
            " AND token IS NOT NULL", (channel, request.phone))]
    pushed = False
    # A sent-again event must not ring twice.
    if added:
        for token in tokens:
            result = push.wake(token)
            pushed = pushed or result == "sent"
            if result == "gone":
                with closing(_db()) as conn, conn:
                    conn.execute("UPDATE phones SET token = NULL"
                                 " WHERE token = ?", (token,))
    return {"stored": True, "pushed": pushed}


@router.post("/poll")
def poll(request: PollRequest) -> dict:
    """Events from the other phone, oldest first."""
    _per_link.check(request.channel)
    channel = _stored_channel(request.channel)
    with closing(_db()) as conn, conn:
        _require_phone(conn, channel, request.phone)
        rows = conn.execute(
            "SELECT seq, body FROM events WHERE channel = ? AND seq > ?"
            " AND received_at >= ? ORDER BY seq LIMIT ?",
            (channel, request.after, int(time.time()) - EVENT_DAYS * _DAY,
             MAX_EVENTS)).fetchall()
        phones = conn.execute(
            "SELECT COUNT(*) FROM phones WHERE channel = ?",
            (channel,)).fetchone()[0]
    events = [json.loads(body) for _, body in rows]
    return {
        "events": [e for e in events if e["phone"] != request.phone],
        "next": rows[-1][0] if rows else request.after,
        "phones": phones,
    }


@router.post("/forget")
def forget(request: _FromPhone) -> dict:
    """Ends the link for both phones and deletes its alerts and phones.

    The hashed channel is kept as a marker, so the other phone learns the
    link was ended on purpose.
    """
    _per_link.check(request.channel)
    channel = _stored_channel(request.channel)
    with closing(_db()) as conn, conn:
        _require_phone(conn, channel, request.phone)
        conn.execute("DELETE FROM events WHERE channel = ?", (channel,))
        conn.execute("DELETE FROM phones WHERE channel = ?", (channel,))
        conn.execute("INSERT OR REPLACE INTO ended VALUES (?, ?)",
                     (channel, int(time.time())))
    return {"forgotten": True}


# -------------------------------------------------------------------- push

def _b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


class Push:
    """Wakes a phone through Firebase Cloud Messaging. Off until set up.

    WIREBRAKE_FCM_PROJECT          Firebase project id
    WIREBRAKE_FCM_SERVICE_ACCOUNT  service account JSON. Leave unset on
                                   Google Cloud, where the server's own
                                   identity is used.
    """

    def __init__(self) -> None:
        self._token = ""
        self._until = 0.0
        self._lock = threading.Lock()

    @property
    def ready(self) -> bool:
        return bool(os.environ.get("WIREBRAKE_FCM_PROJECT", "").strip())

    def _open(self, request: urllib.request.Request) -> dict:
        with urllib.request.urlopen(request, timeout=8) as response:
            return json.loads(response.read(64 * 1024) or b"{}")

    def _access_token(self) -> str:
        with self._lock:
            if time.time() < self._until:
                return self._token
            raw = os.environ.get("WIREBRAKE_FCM_SERVICE_ACCOUNT", "").strip()
            body = self._open(
                self._signed_request(json.loads(raw)) if raw else
                urllib.request.Request(
                    "http://metadata.google.internal/computeMetadata/v1/"
                    "instance/service-accounts/default/token",
                    headers={"Metadata-Flavor": "Google"}))
            self._token = body["access_token"]
            self._until = time.time() + int(body["expires_in"]) - 120
            return self._token

    @staticmethod
    def _signed_request(account: dict) -> urllib.request.Request:
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import padding

        now = int(time.time())
        token_url = "https://oauth2.googleapis.com/token"
        claims = {
            "iss": account["client_email"], "aud": token_url,
            "scope": "https://www.googleapis.com/auth/firebase.messaging",
            "iat": now, "exp": now + 3600,
        }
        unsigned = ".".join(
            _b64(json.dumps(part).encode())
            for part in ({"alg": "RS256", "typ": "JWT"}, claims))
        key = serialization.load_pem_private_key(
            account["private_key"].encode(), password=None)
        signature = key.sign(unsigned.encode(), padding.PKCS1v15(),
                             hashes.SHA256())
        return urllib.request.Request(token_url, data=urllib.parse.urlencode({
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": f"{unsigned}.{_b64(signature)}",
        }).encode())

    def wake(self, token: str) -> str:
        """`sent`, `gone` (the app was removed), or `failed`."""
        if not self.ready:
            return "failed"
        project = os.environ["WIREBRAKE_FCM_PROJECT"].strip()
        try:
            self._open(urllib.request.Request(
                "https://fcm.googleapis.com/v1/projects/"
                f"{urllib.parse.quote(project, safe='')}/messages:send",
                data=json.dumps({"message": {
                    "token": token,
                    "data": {"wirebrake": "family"},
                    "android": {"priority": "HIGH", "ttl": "3600s"},
                }}).encode(),
                headers={"Authorization": f"Bearer {self._access_token()}",
                         "Content-Type": "application/json"}))
            return "sent"
        except urllib.error.HTTPError as error:
            # Never log the response: it can repeat the push address.
            logger.warning("push refused with HTTP %s", error.code)
            return "gone" if error.code == 404 else "failed"
        except Exception as error:  # noqa: BLE001 - the event is stored
            logger.warning("push failed: %s", type(error).__name__)
            return "failed"


push = Push()
