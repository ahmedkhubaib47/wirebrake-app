# WireBrake backend (optional)

The WireBrake app works fully on-device. This FastAPI service is an
optional companion for model/typology bundle updates, a second-opinion
check, family alert relay, and opt-in anonymous usage counters. It
never stores message content.

## Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/health` | none | `{status, version}` |
| POST | `/v1/check` | API key | `{text, amount_usd?}` → `{score, level, signals[{type, evidence, explanation}], typologies[{id, name, confidence}], headline, next_step}`. Evidence quotes are exact substrings of the submitted text. Text is scored in memory only — never stored or logged. Max 20,000 chars. |
| GET | `/v1/bundle` | API key | Ed25519-signed update manifest envelope `{payload, signature_b64, public_key_b64, algorithm: "ed25519", key_id}`. Payload: version, fixed typology/signal taxonomy, model `{version, sha256, url}`, `released_at`, `bundle_sha256`. Returns 503 when no signing key is configured (never serves unsigned). See "Signed bundles". |
| GET | `/v1/bundle/model` | API key | Exported TF-IDF + logistic-regression weights JSON, or 404 if the server has none. |
| POST | `/v1/alerts` | API key | `{family_code, risk_level, timestamp}` → 201. Only the SHA-256 hash of the family code, the risk level, and the timestamp are stored (SQLite). Any extra field (e.g. message content) is rejected with 422. |
| GET | `/v1/alerts/{family_code}` | API key | Alerts stored for that family code. |
| POST | `/v1/family/join`, `send`, `poll`, `forget` | the link's own secret | Live alerts between two linked phones. Fixed words, rough amounts, signed by the phones. See `docs/family-alerts.md`. |
| POST | `/v1/counters` | none (public) | One opt-in anonymous counter event → 201 `{stored: true}`. Enum/banded fields and a calendar date only; see "Anonymous counters" below. |
| GET | `/v1/stats/public` | none (public) | Aggregate counter counts by event type, outcome, and friction level. Cells with fewer than 10 events are omitted. |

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
uvicorn app.main:app --host 127.0.0.1 --port 8000 --no-access-log
```

`--no-access-log` is required, not optional: client IP addresses must
not be logged (see "Anonymous counters"). The Docker image sets it too.

Model weights are read from `../data/model_weights.json` by default
(override with `WIREBRAKE_MODEL_PATH`). Without weights the service runs
rules-only and `/v1/bundle/model` returns 404.

Family alerts also use:

| Variable | Meaning |
|---|---|
| `WIREBRAKE_FAMILY_DB_PATH` | Database file. Put it on a permanent disk. |
| `WIREBRAKE_FAMILY_CODE_PEPPER` | Long random secret, set once. |
| `WIREBRAKE_FCM_PROJECT` | Firebase project id. Unset: no instant wake-up. |
| `WIREBRAKE_FCM_SERVICE_ACCOUNT` | Service account JSON, outside Google Cloud only. |

Run one instance: the database is a file and the rate limits are in memory.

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
  (comma-separated) is set, **except** `POST /v1/counters` and
  `GET /v1/stats/public`, which are public by design: an API key
  embedded in the mobile app is extractable and would prove nothing,
  so counters rely on strict schema validation plus rate limiting. If
  `WIREBRAKE_API_KEYS` is unset, authenticated endpoints **fail closed
  with 503**. Only `WIREBRAKE_ENV=development` (local testing) lets
  them run without keys, with a warning logged per request.
- Request bodies over 64 KB are rejected with 413 before parsing, and
  every response carries `Cache-Control: no-store`, `nosniff`, and
  `X-Frame-Options: DENY`.
- Family codes are stored as HMAC-SHA256 with the server secret
  `WIREBRAKE_FAMILY_CODE_PEPPER` (plain SHA-256 if it is unset; set it
  before the first alert is stored).
- In-memory token-bucket rate limits per API key (per client IP in dev
  mode): 60/min for `/v1/check`, 10/min for `/v1/alerts`, and 60/min
  per client for `/v1/counters` and `/v1/stats/public`, returning 429.
  For the public endpoints the client address is hashed and held only
  in memory as the bucket key — never stored or logged. This is
  single-process only; use a gateway or Redis-backed limiter for
  multiple instances.
- CORS allows no browser origins by default; set
  `WIREBRAKE_CORS_ORIGINS` (comma-separated) if a web client needs it.

## Anonymous counters

`POST /v1/counters` accepts one opt-in usage event per request. The
schema (`app/counters.py`) is the privacy boundary: every field is an
enum, a band, or a tightly formatted version string, unknown fields are
rejected with 422 (`extra="forbid"`), and validation error responses
never echo the submitted input.

| Field | Required | Values |
|---|---|---|
| `event_type` | yes | `verdict_shown`, `brake_shown`, `brake_outcome`, `recovery_started`, `recovery_step_done` |
| `friction_level` | no | integer 0–3 |
| `scam_type` | yes | a typology id from the fixed taxonomy (`grandparent_distress`, `bank_impersonation`, `government_impersonation`, `tech_support`, `toll_fee`, `delivery`, `investment_crypto`, `romance`, `employment_task`, `recovery_scam`), or `other` / `unknown` / `none` |
| `amount_band` | yes | `under_500`, `500_5000`, `5000_50000`, `over_50000`, `unknown` — never an exact amount |
| `rail` | yes | `wire`, `ach`, `bank_transfer`, `instant_payment`, `zelle`, `venmo`, `cash_app`, `paypal`, `gift_card`, `crypto`, `cash`, `check`, `card`, `p2p`, `crypto_atm`, `cash_courier`, `overnight_mail`, `credit_card`, `other`, `unknown`, `none` |
| `outcome` | no | `stopped`, `postponed`, `continued` |
| `app_version` | yes | dotted version, e.g. `0.2.0` (max 24 chars) |
| `policy_version` | yes | short slug or dotted version, e.g. `brake-v2`, `v2`, `2.1` (max 24 chars) |
| `date` | yes | calendar date only, `YYYY-MM-DD`; a datetime with a time is rejected, as is a future date |

Privacy rules for counters — do not weaken these:

- **No message text, ever.** There is no field that can hold it;
  message-like strings (sentences, phone numbers, long strings) fail
  validation in every field, and the SQLite table has `CHECK`
  constraints mirroring the enums as a second line of defence.
- **No identifiers or metadata.** Stored rows contain exactly the
  fields above: no IP address, user agent, device/account id, or
  receipt timestamp. Middleware strips `X-Forwarded-For`, `X-Real-IP`,
  `Forwarded`, and `User-Agent` headers before routing, uvicorn runs
  with `--no-access-log`, and any reverse proxy in front must likewise
  not log client addresses, headers, or bodies for these routes.
- **No API-key reliance.** The endpoint is public; protection is the
  schema plus the 60/min per-client rate limit. Treat submitted
  counters as untrusted aggregate signal, never as per-user truth.
- **Short raw retention.** Run the rollup daily; it folds raw events
  more than 7 days old into daily totals and deletes the raw rows
  (with `secure_delete` + `VACUUM`, so deleted rows do not linger in
  the file):

  ```bash
  cd backend
  python -m app.counters            # cron/systemd-timer, once a day
  # options: --db PATH --retention-days 7
  ```

  The job is idempotent and prints only row counts. Counters live in
  `WIREBRAKE_COUNTERS_DB_PATH`, defaulting to `counters.db` next to the
  alerts database.
- **Small-cell suppression.** `GET /v1/stats/public` returns counts by
  `event_type`, `outcome`, and `friction_level` (raw recent events plus
  daily totals), omitting every cell with fewer than 10 events and
  publishing no grand total, so suppressed cells cannot be recovered by
  subtraction. This is cell suppression, not differential privacy —
  do not add finer breakdowns (e.g. by date or cross-tabs) without
  re-checking that small groups stay hidden.

## Signed bundles

`/v1/bundle` returns the manifest payload signed with Ed25519
(PyNaCl) over its canonical JSON (sorted keys, compact separators,
UTF-8): `{payload, signature_b64, public_key_b64, algorithm:
"ed25519", key_id}`. A client must pin the public key and reject
unsigned, tampered, or unpinned-key bundles. The app stopped using this
endpoint in 3.0 (see `docs/safety-lists.md`); the
signed `payload.model.sha256` likewise binds the model weights.
Full protocol, rotation, and compromise procedure:
`docs/signed-bundles.md`.

Key handling:

- `WIREBRAKE_BUNDLE_SIGNING_KEY` (base64 32-byte seed, from
  `backend/tools/generate_bundle_key.py`) comes from the environment /
  secret store only — never commit it. `WIREBRAKE_BUNDLE_KEY_ID`
  optionally overrides the derived `ed25519-<sha256(pub)[:16]>` id.
- **Unset or malformed key → `/v1/bundle` returns 503.** The service
  never serves an unsigned bundle.
- `WIREBRAKE_ALLOW_DEV_KEY=1` signs with an ephemeral per-process key
  for local development only; shipped apps do not pin it and reject
  those bundles. Never set it in production.

## Privacy

- `/v1/check` text is never stored and never logged (no request-body
  logging anywhere in the service).
- Alerts store only `sha256(family_code)`, `risk_level`, `timestamp`,
  and receipt time. Message content fields are rejected, not ignored.
- Family codes are shared secrets between family members; treat them
  like passwords and use long random codes.
- Counters store only the enum/banded fields and calendar date listed
  under "Anonymous counters" — no IP address, user agent, identifier,
  precise timestamp, or message text. Client addresses exist only as a
  hashed in-memory rate-limit key. Keep access logs off (uvicorn
  `--no-access-log` and the reverse proxy) so addresses are not
  recorded elsewhere either.
- Validation errors never echo submitted input back in the 422 body.

## Tests

```bash
cd backend
pip install pytest==9.2.0 httpx==0.29.0
python -m pytest tests/ -q
```
