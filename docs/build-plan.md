# WireBrake — End-to-End Build Plan (2026-12-16)
Tagline: Put a brake on the scam before the money moves.
Target: United States, English only. Flutter, Android first (iOS-ready codebase).

## 1. Product principles
- Intervene at the money-movement moment; loss-weighted friction (bigger amount = stronger brake).
- Verify identity, never voice. Safe word + callback ladder over voice-clone detection.
- Evidence, not vibes: every warning quotes the exact words that triggered it.
- Elder-first UX: large text, plain English, one clear next step, calm tone.
- Privacy by architecture: on-device scoring first, messages checked and forgotten, no contact upload.
- Honest evaluation: published detection/false-alarm rates from benchmark testing; no vendor-claim accuracy.
- Never blocks the user from their own money or calls; warns, explains, escalates with consent.

## 2. App structure (Flutter)
Feature-first clean architecture:
- lib/app/ — MaterialApp, theme (elder mode scaling), routing (go_router), localization-ready (English only v1)
- lib/features/checker/ — paste/share message, link, number; verdict screen with quoted evidence
- lib/features/conversation/ — conversation risk score, traffic-light escalation, next-step coaching
- lib/features/safeword/ — family safe-word setup wizard, callback ladder, fridge-card generator (PDF/share)
- lib/features/family/ — trusted contacts, escalation alerts, family alert history
- lib/features/brake/ — money-movement friction checklist, cooling-off timer, amount-aware warnings
- lib/features/drills/ — practice scam scenarios (text-based v1; simulated calls later)
- lib/features/recovery/ — if-it-happened playbooks, FTC/IC3/elder-hotline/bank steps
- lib/features/settings/ — elder mode, privacy controls, data deletion
- lib/core/engine/ — scam detection engine (pure Dart, testable): signal detectors, scoring, typology matchers
- lib/core/storage/ — encrypted local storage (flutter_secure_storage + Hive/SQLite), safe word never leaves device
- lib/core/services/ — share-intent intake (Android share sheet), notifications, optional API client
- State: Riverpod. Navigation: go_router. Design: Material 3, high contrast, min 18sp elder mode.
- Android specifics: share intent (receive text from Messages/WhatsApp), app links, notification permission flow. No call-recording (Android restricts it); speakerphone listening mode is roadmap with explicit opt-in.

## 3. Detection engine (on-device first)
Layer 1 — Fixed warning-sign rules (prompt-injection-proof): impersonation, sudden emergency, secrecy, urgency, isolation, authority pressure, unusual payment (gift card/crypto/wire/cash courier), remote-access request, code/password request, link/QR risk. Each hit quotes evidence span.
Layer 2 — Typology matchers: grandparent/distress, bank impersonation, government (IRS/SSA/Medicare), tech support, toll/unpaid fee, delivery, investment/crypto, romance, employment/task, recovery scam. Pattern templates from FTC/IC3 published typologies + BankScamBench generation templates.
Layer 3 — On-device ML classifier: TF-IDF + logistic regression trained offline, exported weights scored in Dart (small, fast, offline). Trained on public datasets + synthetic benchmark data; versioned model card in repo.
Layer 4 (optional, opt-in) — Cloud second opinion: LLM check with structured output constrained to the fixed taxonomy + quoted evidence; only with explicit consent, content not stored.
Scoring: calibrated risk score + traffic light; thresholds tuned for low false alarms on legitimate family messages (benchmark-measured). Amount-aware escalation in brake flow.

## 4. Backend (minimal, phased)
Phase 1: none required. Fully on-device; family alerts via share/SMS intent from user's phone.
Phase 2 (only if needed): lightweight API (FastAPI) for — typology/model updates (signed bundles), optional cloud second opinion, family alert relay (push via FCM), anonymized aggregate stats (opt-in). No message content stored; alerts carry risk level + timestamp only.
Infra: containerized, HTTPS only, API keys per install, rate limiting, abuse controls. Cost ceiling per user enforced.

## 5. Data sources
- FBI IC3 Elder Fraud + AI-descriptor reports; FTC Protecting Older Consumers / Consumer Sentinel (typologies, loss patterns) — cited in repo.
- BankScamBench 480-conversation synthetic set (own research) for training/evaluation; elder-fraud loss modeling for loss-weighted thresholds.
- Public datasets: UCI SMS Spam Collection; public phishing URL datasets (e.g., PhishTank/OpenPhish feeds for link checks, cached); FTC scam alert feeds.
- Synthetic generation: templated scenarios per typology with difficulty tiers; hard negatives (legitimate urgent family messages) to control false alarms.
- No scraped private data, no employer data, no real victim messages. Dataset cards + licenses documented.

## 6. Safety of the app itself
- Privacy: on-device first; checked messages not stored (verdict + date only if user opts in); safe word stored only in device secure storage, never synced, never shown on fridge card; no contact upload; no ads/trackers.
- Security: encrypted local DB, certificate pinning for API, signed model/typology updates, input sanitization (scammer text is untrusted input — detector cannot be talked out of a verdict; evidence quotes validated against source text).
- Abuse prevention: drills clearly labeled practice; no tooling that helps create scams (templates are defensive, stylized, customer-POV); rate limits on cloud checks.
- User safety: never blocks calls/payments; clear "this can be wrong — a low score doesn't prove safety" language; emergency guidance (call bank, FTC reportfraud.ftc.gov, IC3 ic3.gov, Elder Fraud Hotline 1-833-372-8311); accessibility (TalkBack, contrast, large touch targets).
- Store/policy: Google Play financial-services and permissions declarations; no call-log/SMS-read permissions in v1 (share-intent only) to stay policy-safe; privacy policy + data-safety form prepared.
- Legal honesty: not financial/legal advice; not affiliated with banks/government; trademark/domain check before public launch.

## 7. Repo structure (wirebrake)
- README.md (product, architecture, evaluation results, limitations)
- docs/ (market comparison, typology taxonomy, safety/privacy design, model card, data cards)
- app/ (Flutter project: lib/, test/, android/)
- engine/ (detection engine as pure Dart package + tests) — or lib/core/engine if monorepo simplicity wins
- data/ (typology templates, benchmark splits, dataset cards; raw downloads gitignored)
- tools/ (training scripts Python, evaluation harness, model export)
- results/ (benchmark evaluation reports, false-alarm analysis)
- .github/workflows/ via docs/ci-workflow.yml until movable (connector limit)

## 8. Incremental commit plan (build profile over time)
1. Repo scaffold + README + docs (market, plan, safety)
2. Flutter app shell + theme + elder mode + navigation
3. Detection engine v1 (rules + evidence quoting) + unit tests
4. Checker feature (paste/share) + verdict UI
5. Safe-word wizard + callback ladder + fridge card
6. Money-movement brake flow + cooling-off timer
7. Trusted contacts + escalation alerts
8. ML classifier training pipeline + on-device scoring + model card
9. Drills + recovery playbooks
10. Benchmark evaluation + results report
11. Polish, accessibility pass, Play-store readiness (privacy policy, data safety)
Each step = its own honest-dated commit(s) under Ahmed's authorship alone.

## 9. Evaluation
- BankScamBench full set + held-out templates; report detection, false-alarm, loss-weighted prevention with CIs.
- Hard-negative set: legitimate urgent family/bank messages.
- Usability: elder-mode task completion (self-test protocol documented).
- No accuracy claim without benchmark evidence in results/.

## 10. Roadmap after v1
Speakerphone listening mode (opt-in transcription), deepfake video-call prompts, family dashboard, bank/credit-union partner mode, iOS release, typology auto-updates.
