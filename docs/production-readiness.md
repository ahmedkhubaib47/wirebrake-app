# WireBrake production-readiness review (v0.4.1)

Review date: 2026-12-17. Scope: engine, app, backend, CI, release
configuration and user-facing content. Fixes made in this review are in
`CHANGELOG.md` under 0.4.1.

**Bottom line:** the detection engine, privacy design and evaluation
discipline are already at a professional standard. What held WireBrake
back from production was release plumbing and integration: two bugs
that would have shipped silently (a wrong helpline number, and counts
the server rejected), debug-key signing, no backup opt-out, and an
open-by-default backend. Those are fixed. The remaining gaps are
listed below by priority.

## Scorecard

| Area | Before | Now | Remaining |
| --- | --- | --- | --- |
| Detection engine | Strong: fixed rules, evidence quoted from the original text, calibrated, injection-proof, 300+ tests | Input capped at 20,000 characters | Real-world detection 0.61–0.67 (see below) |
| App privacy | Strong: on-device, no trackers, secure storage for secrets | No backup or device transfer; https-only servers | Safe-word screen blocks screenshots (3.0) |
| Counters (impact data) | Broken: every event rejected by the server | Shared contract file, tests on both sides, server baked in at build time | Deploy the server; existing databases need a migration (below) |
| Recovery content | One wrong phone number | Corrected; all numbers and links checked | Outside review by AARP, BBB, Legal Aid |
| Backend | Good schema and privacy design; open if keys were missing | Fails closed, body size limit, security headers, peppered hashes | Single-process rate limiter; no monitoring |
| Release | Debug-key signing; backend tests not in CI | Upload-key signing, signed App Bundle on tags, backend CI | Play Console setup, iOS release |
| Update channel | Signature verification written but never called | Unchanged | Wire it up or remove it (below) |

## Remaining work, by priority

### P0: before the public Google Play release

1. **Create the upload key and CI secrets.**
   `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
   Store `base64 -w0 upload-keystore.jks` as `ANDROID_KEYSTORE_BASE64`, plus
   `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
   Enroll in Play App Signing. Keep a second copy of the keystore offline.
2. **Stop tracking machine files.** These are gitignored but were
   committed earlier, so they still ship with the repository:
   ```
   git rm --cached app/android/local.properties app/.flutter-plugins-dependencies \
     app/ios/Flutter/Generated.xcconfig app/ios/Flutter/flutter_export_environment.sh
   git rm -r --cached app/ios/Flutter/ephemeral
   ```
3. **Deploy the counts server** (Docker image in `backend/`) with
   `WIREBRAKE_API_KEYS`, `WIREBRAKE_FAMILY_CODE_PEPPER` and HTTPS, run
   `python -m app.counters` daily (the rollup job), and set the repository
   variable `WIREBRAKE_COUNTERS_URL`. Until it exists, counts stay off.
4. **Pin a production bundle key** or remove the update feature (P1.3).
5. **Outside review of the Golden Hour recovery steps** before any
   publicity; every step a frightened user follows must be right.

### P1: before scaling past a few hundred users

1. **Background analysis.** Run `ScamEngine.analyze` with
   `Isolate.run` so a slow phone never freezes while checking a long
   conversation.
2. **Protect the safe-word screen** with `FLAG_SECURE` (a small
   method channel in `MainActivity`) so the word cannot appear in a
   screenshot or the recent-apps preview.
3. **Decide on the update channel.** `BundleService` verifies signed
   bundles but no code fetches one, so rule updates currently need an
   app release. Either wire it up (fetch, verify, store, load on start,
   roll back on error) or remove it. If kept, replace the hand-written
   Ed25519 verifier with an audited package once pub.dev is reachable:
   custom cryptography should not guard what the app trusts.
4. **Counters database migration.** SQLite `CHECK` constraints are
   fixed when the table is created. A database created before 0.4.1
   rejects the new rail values; recreate it (it holds no long-term
   data before launch) or copy rows into a new table.
5. **Shared rate limiting** (Redis or the reverse proxy) if the backend
   runs more than one process.
6. **Monitoring without personal data:** uptime check on `/health`,
   alert on 5xx rate, and a weekly count of 422s on `/v1/counters` (a
   rising 422 count means a client is sending values the contract does
   not allow).
7. **Backend and app rule parity.** `backend/app/engine.py` is a
   separate Python port of the Dart rules. Add a parity test over the
   benchmark so the second opinion cannot drift from the app.

### P2: product growth

- iOS release (share extension; Apple Developer Program).
- Spanish localization.
- Device testing on low-end Android phones (2–3 GB RAM) and large
  font sizes, beyond the widget tests.
- Real-world model improvement: train on licensed real scam texts and
  re-measure. Current real-world detection (SmishTank 0.668, Super SMS
  Spam 0.605) is honest and should be described that way in the store
  listing and papers.

## How to verify this release

```
cd engine && dart pub get && dart analyze && dart test
cd app && flutter pub get && flutter analyze && flutter test
cd backend && pip install -r requirements.txt pytest httpx && python -m pytest -q
```

Backend: 62 tests pass. The engine and app tests run in GitHub CI; the
review environment could not download the Dart SDK, so the Dart changes
in 0.4.1 were checked by reading and must pass CI before tagging.
New Dart tests: `engine/test/input_limit_test.dart`,
`app/test/counters_contract_test.dart`.
