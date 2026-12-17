"""The backend counters schema must match data/counters_contract.json.

The app has a mirror test (app/test/counters_contract_test.dart) that
checks every value it can send against the same file. Together they
stop the failure mode where the app sends a value the backend rejects
with 422 and the fire-and-forget client silently drops the event.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app import counters  # noqa: E402

CONTRACT = json.loads(
    (Path(__file__).resolve().parents[2] / "data" / "counters_contract.json")
    .read_text(encoding="utf-8"))


def _values(enum_cls) -> list[str]:
    return [member.value for member in enum_cls]


def test_event_types_match_contract():
    assert _values(counters.EventType) == CONTRACT["event_type"]


def test_scam_types_match_contract():
    assert _values(counters.ScamType) == CONTRACT["scam_type"]


def test_amount_bands_match_contract():
    assert _values(counters.AmountBand) == CONTRACT["amount_band"]


def test_rails_match_contract():
    assert _values(counters.Rail) == CONTRACT["rail"]


def test_outcomes_match_contract():
    assert _values(counters.Outcome) == CONTRACT["outcome"]


def test_every_contract_combination_is_accepted():
    """Each contract value validates in a full event (no 422s)."""
    base = {
        "event_type": "brake_outcome",
        "friction_level": 2,
        "scam_type": "none",
        "amount_band": "unknown",
        "rail": "unknown",
        "outcome": "stopped",
        "app_version": "0.4.1",
        "policy_version": "0.3.0",
        "date": "2026-12-16",
    }
    for field in ("event_type", "scam_type", "amount_band", "rail",
                  "outcome"):
        for value in CONTRACT[field]:
            counters.CounterEvent.model_validate(dict(base, **{field: value}))
