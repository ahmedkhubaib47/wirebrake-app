"""Opt-in anonymous usage counters (v0.2).

Privacy contract — this module is the enforcement point:

- A counter event is a fixed set of enum/banded fields plus a calendar
  date. There is no field that can hold message text, a name, a phone
  number, an amount, or a precise timestamp, and unknown fields are
  rejected (``extra="forbid"``), not ignored.
- Nothing identifying is stored alongside an event: no IP address, no
  user agent, no device/account identifier, no receipt timestamp. The
  raw table's columns are exactly the event fields below.
- Raw events are kept only briefly. ``rollup_counters`` folds events
  older than the retention window (7 days by default) into daily totals
  and deletes the raw rows; run it daily (see backend README).
- Public statistics suppress every cell with fewer than
  ``SUPPRESSION_THRESHOLD`` events, so a rare combination cannot single
  out a small group.

Storage is stdlib ``sqlite3`` — no new dependencies.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sqlite3
from datetime import date as _date
from datetime import datetime, timedelta, timezone
from enum import Enum
from pathlib import Path
from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, field_validator

SUPPRESSION_THRESHOLD = 10
DEFAULT_RETENTION_DAYS = 7

_BACKEND_DIR = Path(__file__).resolve().parent.parent


def default_db_path() -> Path:
    """Counters SQLite path.

    ``WIREBRAKE_COUNTERS_DB_PATH`` wins; otherwise the file sits next to
    the alerts database (``WIREBRAKE_DB_PATH``) so deployments that
    persist that directory persist counters too.
    """
    configured = os.environ.get("WIREBRAKE_COUNTERS_DB_PATH", "")
    if configured:
        return Path(configured)
    alerts_db = os.environ.get("WIREBRAKE_DB_PATH", "")
    if alerts_db:
        return Path(alerts_db).parent / "counters.db"
    return _BACKEND_DIR / "counters.db"


# --------------------------------------------------------------------- enums
# Every free-form-looking field is an enum. A value outside these lists —
# including any message-like string — is rejected with 422 before it can
# reach storage.

class EventType(str, Enum):
    verdict_shown = "verdict_shown"
    brake_shown = "brake_shown"
    brake_outcome = "brake_outcome"
    recovery_started = "recovery_started"
    recovery_step_done = "recovery_step_done"


class ScamType(str, Enum):
    # Mirrors the fixed typology taxonomy in engine.TYPOLOGIES, plus
    # explicit non-answers so clients never need to invent a value.
    grandparent_distress = "grandparent_distress"
    bank_impersonation = "bank_impersonation"
    government_impersonation = "government_impersonation"
    tech_support = "tech_support"
    toll_fee = "toll_fee"
    delivery = "delivery"
    investment_crypto = "investment_crypto"
    romance = "romance"
    employment_task = "employment_task"
    recovery_scam = "recovery_scam"
    other = "other"
    unknown = "unknown"
    none = "none"


class AmountBand(str, Enum):
    # Bands only — an exact amount is never accepted.
    under_500 = "under_500"
    band_500_5000 = "500_5000"
    band_5000_50000 = "5000_50000"
    over_50000 = "over_50000"
    unknown = "unknown"


class Rail(str, Enum):
    wire = "wire"
    ach = "ach"
    bank_transfer = "bank_transfer"
    instant_payment = "instant_payment"
    zelle = "zelle"
    venmo = "venmo"
    cash_app = "cash_app"
    paypal = "paypal"
    gift_card = "gift_card"
    crypto = "crypto"
    cash = "cash"
    check = "check"
    card = "card"
    # App-side rails (engine BrakeRail/PaymentRail, snake_cased). Kept as
    # their own values so research reports can tell a crypto ATM from an
    # exchange transfer, or a cash courier from cash by overnight mail.
    p2p = "p2p"
    crypto_atm = "crypto_atm"
    cash_courier = "cash_courier"
    overnight_mail = "overnight_mail"
    credit_card = "credit_card"
    other = "other"
    unknown = "unknown"
    none = "none"


class Outcome(str, Enum):
    stopped = "stopped"
    postponed = "postponed"
    continued = "continued"


# Version strings are the only non-enum text accepted, so their format is
# pinned down: a dotted numeric version (optionally v-prefixed, optionally
# with a short build suffix) for the app, and a short slug or dotted
# version for the policy. Spaces, phone numbers, and sentences cannot
# match, and length is capped well below anything message-like.
_APP_VERSION_RE = r"^v?\d+\.\d+(?:\.\d+)?(?:[._+-][0-9A-Za-z]{1,12})?$"
_POLICY_VERSION_RE = (
    # v2 / 2 / 2.1 / 2026.12 — but never a bare long digit string such
    # as a phone number.
    r"^(?:v\d{1,4}(?:\.\d{1,4}){0,3}"
    r"|\d{1,4}(?:\.\d{1,4}){1,3}"
    r"|\d{1,3}"
    r"|[a-z][a-z0-9]*(?:[-_][a-z0-9]+){0,3})$")
_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


class CounterEvent(BaseModel):
    """One anonymous counter event. These fields, and no others."""

    model_config = ConfigDict(extra="forbid")

    event_type: EventType
    # strict=True: reject booleans, floats, and numeric strings.
    friction_level: Annotated[
        int | None, Field(default=None, ge=0, le=3, strict=True)]
    scam_type: ScamType
    amount_band: AmountBand
    rail: Rail
    outcome: Outcome | None = None
    app_version: str = Field(min_length=1, max_length=24,
                             pattern=_APP_VERSION_RE)
    policy_version: str = Field(min_length=1, max_length=24,
                                pattern=_POLICY_VERSION_RE)
    # Calendar date only (YYYY-MM-DD). A datetime with a time component
    # is rejected: precise timing is identifying and never needed here.
    date: str = Field(min_length=10, max_length=10)

    @field_validator("date")
    @classmethod
    def _date_only(cls, v: str) -> str:
        if not _DATE_RE.match(v):
            raise ValueError("date must be YYYY-MM-DD (date only, no time)")
        try:
            parsed = _date.fromisoformat(v)
        except ValueError:
            raise ValueError("date must be a valid calendar date") from None
        # One day of slack for clients ahead of UTC; anything further in
        # the future is a bug or an attempt to pollute future totals.
        tomorrow = datetime.now(timezone.utc).date() + timedelta(days=1)
        if parsed > tomorrow:
            raise ValueError("date must not be in the future")
        return v


# ------------------------------------------------------------------- storage

def _check(column: str, enum_cls: type[Enum]) -> str:
    values = ", ".join(f"'{member.value}'" for member in enum_cls)
    return f"CHECK ({column} IN ({values}))"


# CHECK constraints mirror the Pydantic enums as defence in depth: even a
# caller bypassing the API model cannot store a free-form string.
_RAW_TABLE = f"""
CREATE TABLE IF NOT EXISTS counter_events (
    event_type TEXT NOT NULL {_check("event_type", EventType)},
    friction_level INTEGER CHECK (friction_level BETWEEN 0 AND 3),
    scam_type TEXT NOT NULL {_check("scam_type", ScamType)},
    amount_band TEXT NOT NULL {_check("amount_band", AmountBand)},
    rail TEXT NOT NULL {_check("rail", Rail)},
    outcome TEXT {_check("outcome", Outcome)},
    app_version TEXT NOT NULL CHECK (length(app_version) <= 24),
    policy_version TEXT NOT NULL CHECK (length(policy_version) <= 24),
    event_date TEXT NOT NULL CHECK (length(event_date) = 10)
)"""

# Daily totals use sentinel values (-1 / '') instead of NULL so every
# dimension can take part in the primary key.
_DAILY_TABLE = """
CREATE TABLE IF NOT EXISTS counter_daily_totals (
    event_date TEXT NOT NULL,
    event_type TEXT NOT NULL,
    friction_level INTEGER NOT NULL DEFAULT -1,
    scam_type TEXT NOT NULL,
    amount_band TEXT NOT NULL,
    rail TEXT NOT NULL,
    outcome TEXT NOT NULL DEFAULT '',
    app_version TEXT NOT NULL DEFAULT '',
    policy_version TEXT NOT NULL DEFAULT '',
    event_count INTEGER NOT NULL CHECK (event_count > 0),
    PRIMARY KEY (event_date, event_type, friction_level, scam_type,
                 amount_band, rail, outcome, app_version, policy_version)
)"""

_DIMENSIONS = (
    "event_date", "event_type", "friction_level", "scam_type",
    "amount_band", "rail", "outcome", "app_version", "policy_version",
)


def _connect(db_path: str | Path) -> sqlite3.Connection:
    path = Path(db_path)
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(path)
    # Overwrite deleted content instead of leaving it in free pages.
    conn.execute("PRAGMA secure_delete = ON")
    conn.execute(_RAW_TABLE)
    conn.execute(_DAILY_TABLE)
    return conn


def record_event(db_path: str | Path, event: CounterEvent) -> None:
    """Store one validated event. No metadata is added."""
    with _connect(db_path) as conn:
        conn.execute(
            "INSERT INTO counter_events VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (event.event_type.value, event.friction_level,
             event.scam_type.value, event.amount_band.value,
             event.rail.value,
             event.outcome.value if event.outcome else None,
             event.app_version, event.policy_version, event.date))


# -------------------------------------------------------------------- rollup

def rollup_counters(db_path: str | Path,
                    today: _date | None = None,
                    retention_days: int = DEFAULT_RETENTION_DAYS) -> dict:
    """Fold raw events older than the retention window into daily totals.

    Events with ``event_date`` strictly before ``today - retention_days``
    (i.e. more than ``retention_days`` old) are summed into
    ``counter_daily_totals`` and their raw rows are deleted, atomically.
    Recent raw rows are untouched, so re-running the job is idempotent
    and public stats (raw + daily) never double-count.
    """
    if retention_days < 0:
        raise ValueError("retention_days must be >= 0")
    today = today or datetime.now(timezone.utc).date()
    cutoff = (today - timedelta(days=retention_days)).isoformat()

    conn = _connect(db_path)
    try:
        with conn:  # single transaction: aggregate, then delete
            rolled = conn.execute(
                "SELECT COUNT(*) FROM counter_events WHERE event_date < ?",
                (cutoff,)).fetchone()[0]
            if rolled:
                conn.execute(
                    "INSERT INTO counter_daily_totals ("
                    " event_date, event_type, friction_level, scam_type,"
                    " amount_band, rail, outcome, app_version,"
                    " policy_version, event_count)"
                    " SELECT event_date, event_type,"
                    "  COALESCE(friction_level, -1), scam_type,"
                    "  amount_band, rail, COALESCE(outcome, ''),"
                    "  app_version, policy_version, COUNT(*)"
                    " FROM counter_events WHERE event_date < ?"
                    " GROUP BY event_date, event_type,"
                    "  COALESCE(friction_level, -1), scam_type,"
                    "  amount_band, rail, COALESCE(outcome, ''),"
                    "  app_version, policy_version"
                    " ON CONFLICT (event_date, event_type, friction_level,"
                    "  scam_type, amount_band, rail, outcome, app_version,"
                    "  policy_version)"
                    " DO UPDATE SET event_count ="
                    "  counter_daily_totals.event_count"
                    "  + excluded.event_count",
                    (cutoff,))
                deleted = conn.execute(
                    "DELETE FROM counter_events WHERE event_date < ?",
                    (cutoff,)).rowcount
            else:
                deleted = 0
        if deleted:
            # Reclaim pages so deleted raw rows do not linger in the file.
            conn.execute("VACUUM")
    finally:
        conn.close()
    return {"cutoff_date": cutoff, "rolled_up_events": rolled,
            "deleted_raw_rows": deleted}


# --------------------------------------------------------------------- stats

# Fixed whitelist: dimension name -> (raw filter, daily filter). Column
# names come only from this dict, never from request input.
_STAT_DIMENSIONS = {
    "by_event_type": ("event_type", "", ""),
    "by_outcome": ("outcome", "outcome IS NOT NULL", "outcome != ''"),
    "by_friction_level": ("friction_level", "friction_level IS NOT NULL",
                          "friction_level != -1"),
}


def public_stats(db_path: str | Path,
                 threshold: int = SUPPRESSION_THRESHOLD) -> dict:
    """Aggregate counts by event type, outcome, and friction level.

    Combines not-yet-rolled raw events with daily totals. Any cell with
    fewer than ``threshold`` events is omitted entirely (not zeroed), and
    no grand total is published, so suppressed cells cannot be recovered
    by subtraction from a total.
    """
    conn = _connect(db_path)
    try:
        result: dict = {"suppression_threshold": threshold}
        for key, (column, raw_filter, daily_filter) in \
                _STAT_DIMENSIONS.items():
            counts: dict[str, int] = {}
            raw_where = f"WHERE {raw_filter}" if raw_filter else ""
            for value, n in conn.execute(
                    f"SELECT {column}, COUNT(*) FROM counter_events"
                    f" {raw_where} GROUP BY {column}"):
                counts[str(value)] = counts.get(str(value), 0) + n
            daily_where = f"WHERE {daily_filter}" if daily_filter else ""
            for value, n in conn.execute(
                    f"SELECT {column}, SUM(event_count)"
                    f" FROM counter_daily_totals {daily_where}"
                    f" GROUP BY {column}"):
                counts[str(value)] = counts.get(str(value), 0) + n
            result[key] = {
                value: counts[value] for value in sorted(counts)
                if counts[value] >= threshold
            }
        return result
    finally:
        conn.close()


# ----------------------------------------------------------------------- CLI

def main(argv: list[str] | None = None) -> int:
    """Daily rollup job: ``python -m app.counters [--db PATH]``."""
    parser = argparse.ArgumentParser(
        description="Roll old WireBrake counter events into daily totals "
                    "and delete the raw rows.")
    parser.add_argument("--db", default=None,
                        help="counters SQLite path "
                             "(default: WIREBRAKE_COUNTERS_DB_PATH or "
                             "counters.db next to the alerts database)")
    parser.add_argument("--retention-days", type=int,
                        default=DEFAULT_RETENTION_DAYS,
                        help="keep raw events this many days (default 7)")
    args = parser.parse_args(argv)
    summary = rollup_counters(args.db or default_db_path(),
                              retention_days=args.retention_days)
    print(json.dumps(summary, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
