# Changelog

All notable changes to WireBrake are documented here.

## [0.4.0] — 2026-12-16

Blend rebalancing, evidence defanging, and hard-negative
false-alarm repair — the three v0.3 evaluation findings, fixed
and re-measured (`results/v0.4_blend.md`, `v0.4_injection.md`,
`v0.4_realworld.md`, `v0.4_calibration.md`).

### Changed

- **Blend `max(rules, ml)`** replaces
  `max(rules, 0.55·rules + 0.45·ml)`, chosen by a documented
  criterion over 10 candidates, each recalibrated from the same
  cross-fitted pool. Raw real-corpus detection roughly doubles
  (SmishTank 0.335 -> 0.668, Super SMS Spam 0.146 -> 0.605,
  UCI 0.819 -> 0.946). Recalibrated (calibration 0.4.0), the
  trade is explicit: hard-negative FAR 0.200 -> 0.075 and
  danger-band FAR 0.150 -> 0.000, held-out legit FAR
  0.167 -> 0.028, Super/UCI calibrated detection up, calibrated
  SmishTank detection down 0.426 -> 0.361. Thresholds unchanged
  (0.35/0.65); a threshold sweep shows tuning alone could not
  fix the v0.3 danger FAR without collapsing danger detection.
- **Evidence defanging**: quoted links, phone numbers, and
  emails render non-tappable and defanged (`hxxps://… . …`,
  spaced digits, `[at]`) in verdict evidence and in the
  explanation card (template and validated model output);
  generated explanation sentences containing contact details —
  live or defanged — are rejected. Engine quotes stay exact
  substrings internally. Injection strict pass 0.780 -> 0.980,
  planted contacts reproduced in quotes 20/100 -> 0/100.
- **Plain-words + contrast audit**: no phishing/smishing/
  malware/spoofing jargon in user-facing strings (guard test
  added); all audited text/background pairs pass WCAG AA,
  including can't-tell and filled-tile pairs now locked in
  `app/test/contrast_test.dart`.

### Added

- **Release freeze package** — `CITATION.cff` and `.zenodo.json`
  citation metadata (Zenodo-ready; **no DOI has been issued** —
  deposit/upload is still Ahmed's to do), `docs/release-freeze.md`
  manifest with component versions and SHA-256 checksums,
  `docs/feedback-log.md` (outside reviewers PENDING, none received
  yet), `docs/usability-check-pack.md` (protocol only; GSU IRB
  approval not yet obtained, no sessions run), and
  `results/FINAL_evaluation.md` summarizing v0.1–v0.4.
- **Brake trade-off rerun** (`results/v0.4_brake_tradeoff.md`) for
  the v0.4 calibrated probabilities, same draws and thresholds:
  legitimate friction ≥L2 0.310 -> 0.154, prevented share
  0.786 -> 0.787 ($4,266,320 -> $4,270,670 per 1,000 scam
  payments under the labeled base-effectiveness assumption).
  Brake policy artifact stays at policy version 0.3.0 (thresholds
  and rail weights unchanged; only the probability input moved).

### Versions

- App 0.4.0+4, engine 0.4.0, ML model 2.0.0, calibration 0.4.0,
  brake policy 0.3.0. Verified in the finishing pass: engine
  307 tests, app 114 tests, backend 51 tests,
  `flutter analyze --no-fatal-infos` clean, evaluation harness
  `--offline` reports current and `--check-baseline` exit 0.

### Notes

- External items remain pending and are not claimed: Zenodo
  deposit/DOI, license decision, Play Console/store submission
  and release signing, GSU IRB approval, OSF pre-registration,
  outside reviewers (BBB/AARP/Atlanta Legal Aid/GSU participants),
  production bundle-signing key (no key pinned, so the app
  currently rejects all update bundles), backend hosting, Apple
  Developer signing, and trademark/domain checks. See
  `docs/release-freeze.md`.
- The app source remains in a private repository during
  development and is available on request; the public repository
  contains the README, documentation, and this changelog.

## [0.3.0] — 2026-12-16

Calibrated honesty, unfolding-conversation tracking, signed updates,
and a full evaluation harness. Scores now mean something closer to a
probability, the app can say "we can't tell", and real-world corpora
results are published with their uncomfortable numbers.

### Added

- **Calibration + "can't tell"** — isotonic calibration cross-fitted
  over the training pool (grouped by template/family; held-out sets
  never fit on). Held-out ECE 0.186 -> 0.067. Middle band with no
  warning-sign evidence shows "We can't tell. Check using a number
  you already trust" instead of a guess. Brake policy 0.3.0 consumes
  the calibrated probability: legitimate-payment friction >=L2 falls
  0.473 -> 0.310 in simulation at equal dollars prevented. Honest
  cost: danger-band false alarms rise on hard negatives (0 -> 0.150).
- **Case timeline** — add dated messages from one conversation;
  stages named (first contact, trust building, crisis/opportunity,
  payment request, secrecy/urgency, recovery offer), marker where
  risk turned red, ordered-stage bonus tuned on BankScamBench
  (0.03/step), on-device only, one-tap delete.
- **Practice quiz** — short before-and-after quiz around drills,
  per-answer feedback, scores stored only on the device.
- **Signed bundles** — backend signs update bundles with Ed25519
  (key from environment only, fail-closed 503 without it); app
  verifies against a pinned public key and rejects unsigned or
  tampered bundles. No production key pinned yet, so the app
  currently rejects all bundles and keeps its built-in model.
- **Evaluation harness** — one command reruns robustness
  (obfuscation 0.0pp drop; synthetic paraphrase detection 1.000),
  prompt-injection (100 messages; evidence exact 100/100, no
  generated contact leaks), real-world corpora (SmishTank detection
  0.335, Super SMS Spam 0.146 — far below benchmark, blend
  suppression documented), and ablations, with bootstrap CIs and a
  CI regression gate.

## [0.2.0] — 2026-12-16

Loss-weighted brake, explanations, Golden Hour recovery, and honest
counting. Friction now follows expected loss, every verdict can be
explained in plain words, recovery steps are ordered by payment rail,
and anonymous usage counts exist only if the user opts in.

### Added

- **Loss-weighted brake policy** (policy version 0.2.0, versioned
  JSON) — expected loss = scam probability x amount x how hard the
  payment rail is to reverse (starting-assumption weights, labeled).
  Four friction levels from a short note to a suggested 24-hour wait
  with trusted-contact and bank-fraud-line steps. Never blocks;
  outcome (continued / stopped / postponed) recorded on-device.
  Trade-off simulation published: dollars prevented vs friction on
  legitimate payments, assumptions labeled.
- **"Explain this to me"** — plain-words explanation of every verdict
  from quoted evidence, with read-aloud. Template explainer ships;
  on-device AI bridge (ML Kit GenAI) is implemented behind strict
  output validation (evidence quotes must match exactly, no phone
  numbers or links from generated text, verdict never changed by the
  model) and activates only on supported devices.
- **Golden Hour recovery plan** — "I already paid" asks how and
  when, then orders sourced steps by payment rail with a
  time-since-payment timer, recovery-scam warning on every screen,
  and an on-device incident report PDF.
- **Character n-grams** in the classifier (model 2.0.0, word +
  char_wb blocks, Dart/sklearn parity ~1e-15). UCI SMS detection
  0.940 -> 0.946, false alarms 0.016 -> 0.008; hard-negative false
  alarms 0.000 -> 0.025 (flagged in the evaluation report).
- **Opt-in anonymous counters** — off by default. If enabled, the
  app sends only event type, friction level, scam type, amount band,
  rail, outcome, versions, and date. Backend rejects any extra
  field, stores no identifiers or IP addresses, deletes raw rows
  after 7 days, and publishes only aggregate cells of 10 or more.
- **Accessibility checks** — tap-target, label, and contrast
  guideline tests on every main screen; elder mode and 200% text
  scale verified.

## [0.1.0] — 2026-12-16

First release. WireBrake v0.1 is a scam-prevention app for the United
States (English), built with Flutter for Android first with an
iOS-ready codebase from the same source. Detection runs on-device:
fixed warning-sign rules with quoted evidence, scam typology
matchers, and an on-device TF-IDF + logistic regression model. The
app warns, explains, and escalates with consent; it never blocks a
call or a payment.

### Added

- **Three-door home** — one calm home screen with three clear doors:
  check a message, start the brake before sending money, or get help
  if something already happened.
- **Message, link, and number checker** with traffic-light verdicts
  (safe / suspicious / danger), quoted red-flag evidence, and one
  clear next step. Android share-intent intake included.
- **Normalization anti-obfuscation** — text is normalized before
  matching so look-alike characters, inserted spacing or punctuation,
  and leetspeak-style substitutions do not evade the warning-sign
  rules; evidence quotes still come from the original message.
- **Amount and payment-rail extraction** — the engine pulls the
  dollar amount and payment method (wire, gift card, crypto, cash,
  and similar) out of the text so the brake scales with what is at
  risk.
- **Money-movement brake** — friction checklist and cooling-off timer
  before wire, gift-card, crypto, or cash-courier payments, stronger
  for larger amounts.
- **Family safe-word protocol** — setup wizard, caller-says-it-first
  rule, callback ladder, and a printable fridge card that never shows
  the word. The safe word lives only in device secure storage.
- **Trusted-contact escalation** — one-tap family alert carrying risk
  level and time, not message content.
- **Practice drills** — rehearsal scam scenarios, clearly labeled as
  practice.
- **Elder mode** — large text, plain English, high contrast, calm
  guidance, minimal choices.
- **Optional self-hosted backend** (off by default) — taxonomy-
  constrained second opinion, typology/model bundles, and a family
  alert relay. The app is fully functional without it; no paid
  service or API key is used.
- **Privacy by default** — no account, messages checked on-device and
  not stored, verdict history and the online second opinion off by
  default, delete-all-data in settings. See
  [docs/privacy-policy.md](docs/privacy-policy.md).

### Changed

- **Golden Hour recovery plan** — the if-it-happened playbooks (money
  sent, code shared, link clicked) are now named and ordered as the
  Golden Hour recovery plan: bank, FTC, IC3, and elder-hotline steps
  for the first hour.
- **Plain-language pass** — verdicts, guidance, and settings text
  rewritten in plain English throughout.

### Evaluation

- **Evaluation rerun for v0.1** — the integrated Dart engine, exactly
  as shipped, re-evaluated on BankScamBench held-out templates
  (never trained on), hard negatives, and the UCI SMS Spam test
  split, with 95% bootstrap confidence intervals and caveats stated
  plainly in the README. Synthetic benchmark numbers are not
  real-world accuracy; there is no field validation yet.

### Notes

- The app source is in a private repository during development and is
  available on request; this public repository contains the README,
  documentation, and this changelog. CI builds and installable
  artifacts come from the private repository.
- US English only; text-only (no voice or caller-ID analysis); iOS
  share extension not yet included.

## Pre-release

Internal builds before v0.1.0 (2026-12-16) covered the first
end-to-end build — engine, app, backend, and CI for Android and iOS —
and a visual redesign with an explicit contrast system. They were
never publicly released.
