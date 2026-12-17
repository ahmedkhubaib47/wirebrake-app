"""WireBrake anonymous counters tests: schema, privacy, stats, rollup."""

from __future__ import annotations

import os
import sqlite3
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pytest

# Same keys test_api.py configures; setdefault so whichever module is
# imported first, the app sees one consistent configuration. The
# counters DB itself is monkeypatched per test below.
os.environ.setdefault("WIREBRAKE_API_KEYS", "test-key-1,test-key-2")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from fastapi.testclient import TestClient  # noqa: E402

from app import counters, main  # noqa: E402

TODAY = datetime.now(timezone.utc).date()

EVENT = {
    "event_type": "brake_outcome",
    "friction_level": 3,
    "scam_type": "bank_impersonation",
    "amount_band": "5000_50000",
    "rail": "wire",
    "outcome": "stopped",
    "app_version": "0.2.0",
    "policy_version": "brake-v2",
    "date": TODAY.isoformat(),
}

# Message-like payloads that must never be accepted or stored.
SECRET_MESSAGE = ("Hi grandma, it's me, send the bail money by wire "
                  "right now and don't tell anyone")
SECRET_PHONE = "+1-404-933-4231"
SECRET_LONG = "x" * 500


@pytest.fixture()
def client(tmp_path, monkeypatch):
    monkeypatch.setattr(main, "COUNTERS_DB_PATH", tmp_path / "counters.db")
    for limiter in main._LIMITERS.values():
        limiter._buckets.clear()
    return TestClient(main.app)


def _db_bytes(tmp_path) -> bytes:
    raw = b""
    for suffix in ("", "-wal", "-shm", "-journal"):
        path = tmp_path / f"counters.db{suffix}"
        if path.exists():
            raw += path.read_bytes()
    return raw


def _raw_rows(tmp_path):
    conn = sqlite3.connect(tmp_path / "counters.db")
    try:
        return conn.execute(
            "SELECT event_type, friction_level, scam_type, amount_band,"
            " rail, outcome, app_version, policy_version, event_date"
            " FROM counter_events ORDER BY rowid").fetchall()
    finally:
        conn.close()


# ---------------------------------------------------------------- happy path

def test_counter_happy_path_no_auth_needed(client, tmp_path):
    # Public endpoint: no API key, even though keys are configured.
    r = client.post("/v1/counters", json=EVENT)
    assert r.status_code == 201
    assert r.json() == {"stored": True}
    assert _raw_rows(tmp_path) == [(
        "brake_outcome", 3, "bank_impersonation", "5000_50000", "wire",
        "stopped", "0.2.0", "brake-v2", TODAY.isoformat())]


def test_counter_optional_fields_may_be_omitted(client, tmp_path):
    payload = {k: v for k, v in EVENT.items()
               if k not in ("friction_level", "outcome")}
    payload["event_type"] = "verdict_shown"
    assert client.post("/v1/counters", json=payload).status_code == 201
    row = _raw_rows(tmp_path)[0]
    assert row[1] is None and row[5] is None


def test_counter_table_has_no_identifying_columns(client, tmp_path):
    client.post("/v1/counters", json=EVENT)
    conn = sqlite3.connect(tmp_path / "counters.db")
    try:
        columns = [r[1] for r in conn.execute(
            "PRAGMA table_info(counter_events)")]
    finally:
        conn.close()
    # Exactly the event fields: no IP, user agent, identifier, or
    # receipt timestamp column exists to leak into.
    assert columns == ["event_type", "friction_level", "scam_type",
                       "amount_band", "rail", "outcome", "app_version",
                       "policy_version", "event_date"]


def test_existing_endpoints_still_require_auth(client):
    assert client.post("/v1/check", json={"text": "hello"}).status_code == 401
    assert client.get("/v1/bundle").status_code == 401
    assert client.get("/v1/stats/public").status_code == 200


# ------------------------------------------------------------------- privacy

def test_extra_fields_rejected(client):
    for extra in ("message", "text", "phone", "name", "device_id",
                  "amount", "timestamp", "ip"):
        payload = dict(EVENT, **{extra: SECRET_MESSAGE})
        r = client.post("/v1/counters", json=payload)
        assert r.status_code == 422, extra


def test_message_like_strings_rejected_in_every_field(client):
    attacks = [SECRET_MESSAGE, SECRET_PHONE, SECRET_LONG,
               "4049334231", "call me at 404 933 4231 please"]
    for field in EVENT:
        for attack in attacks:
            for limiter in main._LIMITERS.values():
                limiter._buckets.clear()
            r = client.post("/v1/counters",
                            json=dict(EVENT, **{field: attack}))
            assert r.status_code == 422, (field, attack)
            # The 422 body must not echo the submitted content back.
            assert SECRET_MESSAGE not in r.text
            assert SECRET_PHONE not in r.text


def test_rejected_content_never_reaches_db_bytes(client, tmp_path):
    assert client.post("/v1/counters", json=EVENT).status_code == 201
    for field in EVENT:
        for attack in (SECRET_MESSAGE, SECRET_PHONE, SECRET_LONG):
            for limiter in main._LIMITERS.values():
                limiter._buckets.clear()
            client.post("/v1/counters",
                        json=dict(EVENT, **{field: attack}))
    client.post("/v1/counters", json=dict(EVENT, message=SECRET_MESSAGE))
    raw = _db_bytes(tmp_path)
    assert SECRET_MESSAGE.encode() not in raw
    assert SECRET_PHONE.encode() not in raw
    assert b"404-933-4231" not in raw
    assert b"grandma" not in raw
    assert SECRET_LONG.encode() not in raw
    # Only the one valid event was stored.
    assert len(_raw_rows(tmp_path)) == 1


def test_date_must_be_date_only(client):
    for bad in (f"{TODAY.isoformat()}T12:34:56Z",
                f"{TODAY.isoformat()} 12:34:56",
                "12/16/2026", "2026-02-30", "yesterday"):
        r = client.post("/v1/counters", json=dict(EVENT, date=bad))
        assert r.status_code == 422, bad
    future = (TODAY + timedelta(days=30)).isoformat()
    assert client.post("/v1/counters",
                       json=dict(EVENT, date=future)).status_code == 422


def test_enum_and_range_validation(client):
    bad_payloads = [
        dict(EVENT, event_type="payment_sent"),
        dict(EVENT, scam_type="totally_new_scam"),
        dict(EVENT, amount_band="12345"),
        dict(EVENT, rail="carrier_pigeon"),
        dict(EVENT, outcome="paid_anyway"),
        dict(EVENT, friction_level=4),
        dict(EVENT, friction_level=-1),
        dict(EVENT, friction_level=2.5),
        dict(EVENT, friction_level=True),
        dict(EVENT, friction_level="3"),
        dict(EVENT, app_version="version two point oh"),
        dict(EVENT, policy_version=""),
    ]
    for payload in bad_payloads:
        for limiter in main._LIMITERS.values():
            limiter._buckets.clear()
        assert client.post("/v1/counters",
                           json=payload).status_code == 422, payload


def test_version_formats_accepted(client):
    for app_version, policy_version in (
            ("0.2.0", "v2"), ("v1.10.3", "2.1"),
            ("0.2.0+build7", "brake-policy-v2"), ("2.0", "2026.12")):
        for limiter in main._LIMITERS.values():
            limiter._buckets.clear()
        payload = dict(EVENT, app_version=app_version,
                       policy_version=policy_version)
        assert client.post("/v1/counters",
                           json=payload).status_code == 201, payload


# --------------------------------------------------------------- rate limits

def test_counters_rate_limited(client):
    codes = [client.post("/v1/counters", json=EVENT).status_code
             for _ in range(65)]
    assert codes[:60] == [201] * 60
    assert 429 in codes[60:]


# --------------------------------------------------------------------- stats

def _seed(db_path, count, **overrides):
    payload = dict(EVENT, **overrides)
    event = counters.CounterEvent(**payload)
    for _ in range(count):
        counters.record_event(db_path, event)


def test_stats_suppress_cells_under_10(client, tmp_path):
    db = tmp_path / "counters.db"
    _seed(db, 12)  # brake_outcome / stopped / friction 3
    _seed(db, 10, event_type="brake_shown", outcome=None,
          friction_level=2)
    _seed(db, 3, event_type="verdict_shown", outcome="continued",
          friction_level=0)
    _seed(db, 9, event_type="recovery_started", outcome="postponed",
          friction_level=1)

    body = client.get("/v1/stats/public").json()
    assert body["suppression_threshold"] == 10
    assert body["by_event_type"] == {"brake_outcome": 12,
                                     "brake_shown": 10}
    # 3 continued and 9 postponed are suppressed: omitted, not zeroed.
    assert body["by_outcome"] == {"stopped": 12}
    assert body["by_friction_level"] == {"2": 10, "3": 12}
    assert "total" not in body and "total_events" not in body


def test_stats_empty_when_no_events(client):
    body = client.get("/v1/stats/public").json()
    assert body == {"suppression_threshold": 10, "by_event_type": {},
                    "by_outcome": {}, "by_friction_level": {}}


# -------------------------------------------------------------------- rollup

def test_rollup_moves_old_events_and_deletes_raw(client, tmp_path):
    db = tmp_path / "counters.db"
    old = (TODAY - timedelta(days=8)).isoformat()
    older = (TODAY - timedelta(days=30)).isoformat()
    boundary = (TODAY - timedelta(days=7)).isoformat()  # exactly 7: kept
    _seed(db, 12, date=old)
    _seed(db, 5, date=older, event_type="verdict_shown", outcome=None,
          friction_level=1)
    _seed(db, 2, date=boundary)
    _seed(db, 1, date=TODAY.isoformat())

    summary = counters.rollup_counters(db, today=TODAY)
    assert summary["rolled_up_events"] == 17
    assert summary["deleted_raw_rows"] == 17
    assert summary["cutoff_date"] == boundary

    remaining = _raw_rows(tmp_path)
    assert len(remaining) == 3
    assert {row[8] for row in remaining} == {boundary, TODAY.isoformat()}

    conn = sqlite3.connect(db)
    try:
        daily = conn.execute(
            "SELECT event_date, event_type, event_count"
            " FROM counter_daily_totals ORDER BY event_date").fetchall()
    finally:
        conn.close()
    assert daily == [(older, "verdict_shown", 5),
                      (old, "brake_outcome", 12)]

    # Stats still count rolled-up events (raw + daily, no double count):
    # 12 old + 2 boundary + 1 today brake_outcome/stopped/friction 3.
    body = client.get("/v1/stats/public").json()
    assert body["by_event_type"] == {"brake_outcome": 15}
    assert body["by_outcome"] == {"stopped": 15}
    assert body["by_friction_level"] == {"3": 15}

    # Idempotent: a second run has nothing left to roll up.
    again = counters.rollup_counters(db, today=TODAY)
    assert again["rolled_up_events"] == 0
    assert again["deleted_raw_rows"] == 0
    body = client.get("/v1/stats/public").json()
    assert body["by_event_type"] == {"brake_outcome": 15}


def test_rollup_cli(client, tmp_path, capsys):
    db = tmp_path / "counters.db"
    _seed(db, 4, date=(TODAY - timedelta(days=10)).isoformat())
    assert counters.main(["--db", str(db)]) == 0
    out = capsys.readouterr().out
    assert '"deleted_raw_rows": 4' in out
    assert _raw_rows(tmp_path) == []
