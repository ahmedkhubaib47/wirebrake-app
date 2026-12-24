"""Live family alerts: relay rules, privacy limits, and push."""

from __future__ import annotations

import hashlib
import hmac
import io
import json
import os
import secrets
import time
import urllib.error
from pathlib import Path

import pytest

os.environ.setdefault("WIREBRAKE_API_KEYS", "test-key-1,test-key-2")

from fastapi.testclient import TestClient  # noqa: E402

from app import family, main  # noqa: E402

VECTORS = json.loads((Path(__file__).resolve().parents[2] / "data" /
                      "family_link_vectors.json").read_text())


@pytest.fixture()
def client(monkeypatch, tmp_path):
    monkeypatch.setenv("WIREBRAKE_FAMILY_DB_PATH", str(tmp_path / "f.db"))
    monkeypatch.delenv("WIREBRAKE_FCM_PROJECT", raising=False)
    monkeypatch.setattr(family, "_per_link", family._Limiter(1000))
    monkeypatch.setattr(family, "_new_links", family._Limiter(1000))
    return TestClient(main.app)


CHANNEL = "ab" * 32
MOM, SARA, OTHER = "11" * 16, "22" * 16, "33" * 16


def event(phone=MOM, **over):
    return {"id": secrets.token_hex(16), "kind": "help", "re": "",
            "band": "500_5000", "rail": "gift_card", "at": int(time.time()),
            "phone": phone, "mac": "0" * 64, **over}


def call(client, path, phone=MOM, channel=CHANNEL, **body):
    return client.post(f"/v1/family/{path}",
                       json={"channel": channel, "phone": phone, **body})


def link(client):
    assert call(client, "join").json() == {"phones": 1}
    assert call(client, "join", SARA).json() == {"phones": 2}


def test_alert_reaches_the_other_phone_and_the_answer_comes_back(client):
    link(client)
    alert = event()
    r = call(client, "send", event=alert)
    assert r.status_code == 201 and r.json() == {"stored": True,
                                                 "pushed": False}
    got = call(client, "poll", SARA).json()
    assert got["events"] == [alert] and got["phones"] == 2
    # Own events are not echoed back.
    assert call(client, "poll").json()["events"] == []
    answer = event(SARA, kind="stop", re=alert["id"])
    call(client, "send", SARA, event=answer)
    assert call(client, "poll").json()["events"] == [answer]
    # `next` skips what was already read.
    again = call(client, "poll", SARA, after=got["next"]).json()
    assert again["events"] == []


def test_a_third_phone_cannot_join_or_read(client):
    link(client)
    assert call(client, "join", OTHER).status_code == 409
    assert call(client, "poll", OTHER).status_code == 404
    assert call(client, "send", OTHER,
                event=event(OTHER)).status_code == 404
    # An unknown link answers the same way.
    assert call(client, "poll", channel="cd" * 32).status_code == 404


@pytest.mark.parametrize("extra", [
    {"text": "hi"}, {"name": "Sara"}, {"kind": "ok_to_pay"},
    {"band": "$4,312"}, {"rail": "Bob"}, {"id": "x"}, {"at": 5},
])
def test_content_and_unknown_values_are_refused(client, extra):
    link(client)
    r = call(client, "send", event={**event(), **extra})
    assert r.status_code == 422


def test_cannot_send_as_the_other_phone(client):
    link(client)
    assert call(client, "send", event=event(SARA)).status_code == 422


def test_sending_twice_stores_and_rings_once(client, monkeypatch):
    link(client)
    call(client, "join", SARA, push_token="t" * 40)
    rang = []
    monkeypatch.setattr(family.push, "wake",
                        lambda t: rang.append(t) or "sent")
    alert = event()
    assert call(client, "send", event=alert).json()["pushed"] is True
    call(client, "send", event=alert)
    assert rang == ["t" * 40]
    assert len(call(client, "poll", SARA).json()["events"]) == 1


def test_a_removed_app_is_not_pushed_again(client, monkeypatch):
    link(client)
    call(client, "join", SARA, push_token="t" * 40)
    rang = []
    monkeypatch.setattr(family.push, "wake",
                        lambda t: rang.append(t) or "gone")
    assert call(client, "send", event=event()).json()["pushed"] is False
    call(client, "send", event=event())
    assert len(rang) == 1


def test_forget_deletes_everything_for_both(client):
    link(client)
    call(client, "send", event=event())
    assert call(client, "forget", SARA).json() == {"forgotten": True}
    with family._db() as conn:
        for table in ("phones", "events"):
            assert conn.execute(
                f"SELECT COUNT(*) FROM {table}").fetchone()[0] == 0
    # On purpose, so the phones do not join again by themselves.
    assert call(client, "poll").status_code == 410
    assert call(client, "join").status_code == 410


def test_a_lost_database_can_be_rejoined(client):
    link(client)
    os.remove(os.environ["WIREBRAKE_FAMILY_DB_PATH"])
    assert call(client, "poll").status_code == 404
    link(client)


def test_old_events_are_not_returned_and_get_deleted(client):
    link(client)
    call(client, "send", event=event())
    with family._db() as conn:
        conn.execute("UPDATE events SET received_at = received_at - ?",
                     (8 * 86_400,))
    assert call(client, "poll", SARA).json()["events"] == []
    call(client, "join")
    with family._db() as conn:
        assert conn.execute("SELECT COUNT(*) FROM events").fetchone()[0] == 0


def test_the_database_holds_no_usable_channel(client, monkeypatch):
    monkeypatch.setenv("WIREBRAKE_FAMILY_CODE_PEPPER", "secret")
    link(client)
    with family._db() as conn:
        stored = {r[0] for r in conn.execute("SELECT channel FROM phones")}
    assert stored == {hmac.new(b"secret", CHANNEL.encode(),
                               hashlib.sha256).hexdigest()}


def test_a_link_is_rate_limited(client, monkeypatch):
    link(client)
    monkeypatch.setattr(family, "_per_link", family._Limiter(3))
    codes = [call(client, "poll").status_code for _ in range(4)]
    assert codes == [200, 200, 200, 429]


def test_only_the_newest_events_are_kept(client, monkeypatch):
    monkeypatch.setattr(family, "MAX_EVENTS", 3)
    link(client)
    ids = []
    for _ in range(5):
        e = event()
        ids.append(e["id"])
        call(client, "send", event=e)
    kept = call(client, "poll", SARA).json()["events"]
    assert [e["id"] for e in kept] == ids[-3:]


def test_push_carries_no_content(monkeypatch):
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import rsa

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    pem = key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
        serialization.NoEncryption()).decode()
    monkeypatch.setenv("WIREBRAKE_FCM_PROJECT", "wb")
    monkeypatch.setenv("WIREBRAKE_FCM_SERVICE_ACCOUNT", json.dumps(
        {"client_email": "x@wb.iam", "private_key": pem}))
    asked = []

    def opened(request, timeout):
        asked.append(request)
        body = {"access_token": "tok", "expires_in": 3600}
        return io.BytesIO(json.dumps(body).encode())

    monkeypatch.setattr(family.urllib.request, "urlopen", opened)
    push = family.Push()
    assert push.wake("phone-1") == "sent"
    assert push.wake("phone-1") == "sent"
    # One sign-in, two sends.
    assert [r.full_url.split("/")[2] for r in asked] == [
        "oauth2.googleapis.com", "fcm.googleapis.com", "fcm.googleapis.com"]
    message = json.loads(asked[1].data)["message"]
    assert message["data"] == {"wirebrake": "family"}
    assert "notification" not in message

    def gone(request, timeout):
        raise urllib.error.HTTPError("u", 404, "no", {}, None)

    monkeypatch.setattr(family.urllib.request, "urlopen", gone)
    assert push.wake("phone-1") == "gone"


def test_push_is_off_without_a_project(monkeypatch):
    monkeypatch.delenv("WIREBRAKE_FCM_PROJECT", raising=False)
    assert family.Push().wake("x") == "failed"


def test_signing_matches_the_phones(client):
    """The same vectors are checked by the Dart and Kotlin tests."""
    secret = VECTORS["secret"]
    assert hashlib.sha256(
        f"wirebrake-family-channel:{secret}".encode()
    ).hexdigest() == VECTORS["channel"]
    key = hashlib.sha256(f"wirebrake-family-mac:{secret}".encode()).digest()
    e = VECTORS["event"]
    line = "|".join(["1", e["id"], e["kind"], e["re"], e["band"], e["rail"],
                     str(e["at"]), e["phone"]])
    assert hmac.new(key, line.encode(),
                    hashlib.sha256).hexdigest() == e["mac"]
    # And the server accepts that exact event.
    phone = e["phone"]
    call(client, "join", phone, channel=VECTORS["channel"])
    assert call(client, "send", phone, channel=VECTORS["channel"],
                event=e).status_code == 201
