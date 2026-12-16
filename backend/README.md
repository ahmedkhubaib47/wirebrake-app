# WireBrake backend (optional)

The WireBrake app works fully on-device. This FastAPI service is an
optional companion for model/typology bundle updates, a second-opinion
check, and family alert relay. It never stores message content.

## Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/health` | none | `{status, version}` |
| POST | `/v1/check` | API key | `{text, amount_usd?}` → `{score, level, signals[{type, evidence, explanation}], typologies[{id, name, confidence}], headline, next_step}`. Evidence quotes are exact substrings of the submitted text. Text is scored in memory only — never stored or logged. Max 20,000 chars. |
| GET | `/v1/bundle` | API key | Update manifest: version, fixed typology/signal taxonomy, model `{version, sha256, url}`, `released_at`, and `bundle_sha256` over the canonical manifest. |
| GET | `/v1/bundle/model` | API key | Exported TF-IDF + logistic-regression weights JSON, or 404 if the server has none. |
| POST | `/v1/alerts` | API key | `{family_code, risk_level, timestamp}` → 201. Only the SHA-256 hash of the family code, the risk level, and the timestamp are stored (SQLite). Any extra field (e.g. message content) is rejected with 422. |
| GET | `/v1/alerts/{family_code}` | API key | Alerts stored for that family code. |

Levels: `low` (< 0.35), `suspicious` (0.35–0.65), `danger` (≥ 0.65).
A payment amount of $10,000+ escalates `suspicious` to `danger`
(amount-aware friction; it never lowers a level).

The taxonomy is fixed in code (`app/engine.py`). Submitted text can only
trigger signals from that taxonomy; it cannot rename typologies, remove
signals, or talk the score down. Known prompt-injection phrases are
stripped before ML scoring so appended manipulation text cannot dilute
the ML probability.

## Run locally

```bash
cd backend
python -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env   # set WIREBRAKE_API_KEYS
export $(grep -v '^#' .env | xargs)
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Model weights are read from `../data/model_weights.json` by default
(override with `WIREBRAKE_MODEL_PATH`). Without weights the service runs
rules-only and `/v1/bundle/model` returns 404.

## Run with Docker

From the repository root (so `data/model_weights.json` is in context):

```bash
docker build -f backend/Dockerfile -t wirebrake-backend .
docker run --rm -p 8000:8000 \
  -e WIREBRAKE_API_KEYS=replace-with-a-long-random-key \
  wirebrake-backend
```

The image runs as a non-root user and defines a `/health` healthcheck.
Put it behind HTTPS (reverse proxy / load balancer) in production;
the service itself speaks plain HTTP.

## Auth, rate limits, CORS

- `X-API-Key` header required on `/v1/*` when `WIREBRAKE_API_KEYS`
  (comma-separated) is set. If it is unset the service runs in **dev
  mode**: requests are allowed and a warning is logged. Never deploy
  dev mode.
- In-memory token-bucket rate limits per API key (per client IP in dev
  mode): 60/min for `/v1/check`, 10/min for `/v1/alerts`, returning 429.
  This is single-process only; use a gateway or Redis-backed limiter
  for multiple instances.
- CORS allows no browser origins by default; set
  `WIREBRAKE_CORS_ORIGINS` (comma-separated) if a web client needs it.

## Bundle integrity — hash manifest, not signing

`/v1/bundle` carries SHA-256 digests of the manifest and the model
weights so clients can detect corrupted downloads. A hash served by the
same server does **not** protect against a malicious or compromised
server. Before production use, sign the manifest with a real signing
key (e.g. Ed25519) whose public half is pinned in the app, and verify
the signature on-device before applying any bundle.

## Privacy

- `/v1/check` text is never stored and never logged (no request-body
  logging anywhere in the service).
- Alerts store only `sha256(family_code)`, `risk_level`, `timestamp`,
  and receipt time. Message content fields are rejected, not ignored.
- Family codes are shared secrets between family members; treat them
  like passwords and use long random codes.

## Tests

```bash
cd backend
pip install pytest==9.2.0 httpx==0.29.0
python -m pytest tests/ -q
```
