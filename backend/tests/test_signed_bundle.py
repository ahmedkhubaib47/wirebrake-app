"""Signed-bundle tests: Ed25519 envelope, tamper rejection, fail-closed
behaviour when no signing key is configured.

The fixed seed below is a published test vector (bytes 0..31), shared
with app/test/bundle_verify_test.dart for cross-language verification.
It must never be used as a real signing key.
"""

from __future__ import annotations

import base64
import hashlib
import json
import os
import sys
import tempfile
from pathlib import Path

import pytest
from nacl.exceptions import BadSignatureError
from nacl.signing import SigningKey, VerifyKey

_TMP = tempfile.mkdtemp(prefix="wirebrake-signed-bundle-tests-")
os.environ.setdefault("WIREBRAKE_API_KEYS", "test-key-1")
os.environ.setdefault("WIREBRAKE_DB_PATH", str(Path(_TMP) / "alerts.db"))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from fastapi.testclient import TestClient  # noqa: E402

from app import main  # noqa: E402

AUTH = {"X-API-Key": "test-key-1"}
TEST_SEED = bytes(range(32))
TEST_SEED_B64 = base64.b64encode(TEST_SEED).decode("ascii")
TEST_PUBLIC_B64 = "A6EHv/POEL4dcN0Y50vAmWfk1jCbpQ1fHdyGZBJVMbg="
TEST_KEY_ID = "ed25519-56475aa75463474c"


@pytest.fixture()
def client():
    for limiter in main._LIMITERS.values():
        limiter._buckets.clear()
    return TestClient(main.app)


@pytest.fixture()
def signed_client(client, monkeypatch):
    monkeypatch.setenv("WIREBRAKE_BUNDLE_SIGNING_KEY", TEST_SEED_B64)
    monkeypatch.delenv("WIREBRAKE_BUNDLE_KEY_ID", raising=False)
    monkeypatch.delenv("WIREBRAKE_ALLOW_DEV_KEY", raising=False)
    return client


def _canonical(payload) -> bytes:
    return json.dumps(payload, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=False).encode("utf-8")


def test_bundle_envelope_shape_and_signature(signed_client):
    r = signed_client.get("/v1/bundle", headers=AUTH)
    assert r.status_code == 200
    body = r.json()
    assert body["algorithm"] == "ed25519"
    assert body["key_id"] == TEST_KEY_ID
    assert body["public_key_b64"] == TEST_PUBLIC_B64
    payload = body["payload"]
    assert payload["version"] and payload["released_at"]
    assert payload["model"]["url"] == "/v1/bundle/model"
    # bundle_sha256 covers the payload core (everything but itself).
    claimed = payload.pop("bundle_sha256")
    assert hashlib.sha256(_canonical(payload)).hexdigest() == claimed
    payload["bundle_sha256"] = claimed
    # Signature verifies with PyNaCl over the canonical payload.
    VerifyKey(base64.b64decode(body["public_key_b64"])).verify(
        _canonical(payload), base64.b64decode(body["signature_b64"]))


def test_tampered_payload_fails_verification(signed_client):
    body = signed_client.get("/v1/bundle", headers=AUTH).json()
    payload = dict(body["payload"])
    payload["released_at"] = "2999-01-01T00:00:00Z"
    with pytest.raises(BadSignatureError):
        VerifyKey(base64.b64decode(body["public_key_b64"])).verify(
            _canonical(payload), base64.b64decode(body["signature_b64"]))


def test_missing_signing_key_returns_503(client, monkeypatch):
    monkeypatch.delenv("WIREBRAKE_BUNDLE_SIGNING_KEY", raising=False)
    monkeypatch.delenv("WIREBRAKE_ALLOW_DEV_KEY", raising=False)
    r = client.get("/v1/bundle", headers=AUTH)
    assert r.status_code == 503
    assert "signature_b64" not in r.text


def test_malformed_signing_key_returns_503(client, monkeypatch):
    monkeypatch.setenv("WIREBRAKE_BUNDLE_SIGNING_KEY", "not-base64!!")
    r = client.get("/v1/bundle", headers=AUTH)
    assert r.status_code == 503
    monkeypatch.setenv(
        "WIREBRAKE_BUNDLE_SIGNING_KEY",
        base64.b64encode(b"too short").decode("ascii"))
    assert client.get("/v1/bundle", headers=AUTH).status_code == 503


def test_dev_key_only_with_explicit_flag(client, monkeypatch):
    monkeypatch.delenv("WIREBRAKE_BUNDLE_SIGNING_KEY", raising=False)
    monkeypatch.setenv("WIREBRAKE_ALLOW_DEV_KEY", "1")
    r = client.get("/v1/bundle", headers=AUTH)
    assert r.status_code == 200
    body = r.json()
    assert body["key_id"] == "dev-ephemeral"
    VerifyKey(base64.b64decode(body["public_key_b64"])).verify(
        _canonical(body["payload"]),
        base64.b64decode(body["signature_b64"]))
    # Turning the flag off fails closed again, even though an ephemeral
    # key now exists in-process.
    monkeypatch.delenv("WIREBRAKE_ALLOW_DEV_KEY")
    assert client.get("/v1/bundle", headers=AUTH).status_code == 503


def test_configured_key_id_is_reported(client, monkeypatch):
    monkeypatch.setenv("WIREBRAKE_BUNDLE_SIGNING_KEY", TEST_SEED_B64)
    monkeypatch.setenv("WIREBRAKE_BUNDLE_KEY_ID", "bundle-2027-01")
    body = client.get("/v1/bundle", headers=AUTH).json()
    assert body["key_id"] == "bundle-2027-01"


def test_cross_language_vector():
    """The exact vector embedded in app/test/bundle_verify_test.dart."""
    payload = {
        "version": "1.0.0",
        "engine_version": "test",
        "released_at": "2026-12-16T00:00:00Z",
        "model": {"version": "v1", "sha256": "abc123",
                  "url": "/v1/bundle/model"},
        "typologies": [{"id": "bank_impersonation",
                        "name": "Bank impersonation"}],
    }
    key = SigningKey(TEST_SEED)
    assert base64.b64encode(bytes(key.verify_key)).decode() == \
        TEST_PUBLIC_B64
    signature = key.sign(_canonical(payload)).signature
    assert base64.b64encode(signature).decode() == (
        "WVdCFFBIAtaHzjwb3rlJ4buG9TCtX/vvp12SH8qcFQGzVCraoojB7dY2WthgkW"
        "uf36GQKHHoRA/Yq3K8jxPEBA==")
