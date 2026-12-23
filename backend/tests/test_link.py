"""Opt-in link lookup (/v1/link). Google is never called from tests."""

from __future__ import annotations

import urllib.error

import pytest

from .test_api import AUTH, client, main  # noqa: F401


@pytest.fixture()
def seen(monkeypatch):
    calls = []
    monkeypatch.setenv("WIREBRAKE_WEB_RISK_KEY", "k")
    monkeypatch.setattr(
        main, "_web_risk_threats",
        lambda url, key: calls.append(url) or (
            ["SOCIAL_ENGINEERING"] if "bad" in url else []))
    return calls


def _post(client, url):
    return client.post("/v1/link", json={"url": url}, headers=AUTH)


def test_needs_api_key(client):
    assert client.post("/v1/link",
                       json={"url": "https://a.example"}).status_code == 401


def test_not_configured(client, monkeypatch):
    monkeypatch.delenv("WIREBRAKE_WEB_RISK_KEY", raising=False)
    assert _post(client, "https://a.example").status_code == 503


def test_listed_and_unlisted(client, seen):
    assert _post(client, "https://bad.example/x").json()["listed"] is True
    body = _post(client, "https://ok.example").json()
    assert body == {"listed": False, "threats": []}


def test_private_parts_are_removed(client, seen):
    _post(client, "https://a.example/p?email=me@example.com#code=1")
    assert seen == ["https://a.example/p"]


@pytest.mark.parametrize("url", ["ftp://a.example", "javascript:alert(1)",
                                 "https://", "hello"])
def test_only_web_addresses(client, seen, url):
    assert _post(client, url).status_code == 422
    assert seen == []


def test_failure_does_not_echo_the_address(client, monkeypatch):
    monkeypatch.setenv("WIREBRAKE_WEB_RISK_KEY", "k")

    def fail(url, key):
        raise urllib.error.URLError("no route to secret.example")
    monkeypatch.setattr(main, "_web_risk_threats", fail)
    r = _post(client, "https://secret.example")
    assert r.status_code == 502
    assert "secret" not in r.text
