# Changelog

All notable changes to WireBrake are documented here.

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
