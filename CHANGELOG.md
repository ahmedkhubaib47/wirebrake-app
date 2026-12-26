# Changelog

All notable changes to WireBrake are documented here.

## [7.0.0] — release candidate

Talk to WireBrake: an offline guide with prepared answers. See [the 7.0
report](docs/v7-report.md).

Added
- Talk to WireBrake: type a few words or tap, and get one next step. It
  remembers the talk, writes what to say to the bank, prepares a call or text
  for the user to open, and asks what happened. No AI, server, or internet.
- Corrections: "actually it was Venmo" changes the facts, the advice, and the
  words to say, and cancels a call that was ready to open.
- Danger to a person comes first, with 988 and 911 one press away.
- Pasted text is asked about first. Numbers inside it are never dialed.
- "Talk it through" from Before I pay, I already paid, and a case. The guide
  asks before it uses the open case.
- A practice story, "Talk it through".

## [6.0.0] — release candidate

An honest checker, help for a worried relative, and the weeks after a
report. See [the 6.0 report](docs/v6-report.md).

Changed
- A message with no known warning signs now says "I can't tell". It used to
  say "Low" with a score, which could reassure someone about to pay. Four
  plain questions (money, a code, a new contact, pressure) decide what to do
  next. No answer ever says a message is safe.
- "Danger" needs at least one sign the app can show. The model alone can ask
  the user to check, and it no longer judges texts under five words.
- Choosing how the money went no longer moves the buttons. Advice appears
  below, with a button that goes to it.
- Server settings are folded away under "For developers".

Added
- I'm worried about someone: first words, questions, replies, and one small
  step to agree on, by kind of scam. Nothing is saved and nobody is watched.
- After the report: who was told, reference numbers, answers, what to ask
  next, and a follow-up day with a private reminder. When a bank says no, it
  gives the questions for a second review and how the CFPB complaint works.
- Facts for a report form: one page to print, copy, or send to yourself. It
  lists what is still missing.
- 42 new warning-sign rules that describe the move a scam makes.
- Steps for turning on Google's own scam warnings in Messages and Phone.
- "Did they show you a registration, license or certificate?" in the
  investment check. Registered is not the same as allowed.
- A practice story, "The bank said no". Official numbers open in practice,
  and still only pretend to dial.
- Cases can hold a transaction number and how the other side made contact.

Fixed
- White clock and battery icons on the dark practice bar. The story can be
  read again by its name.
- The FBI source line now says what it is.

## [5.0.0] — release candidate

Help with a payment decision while it is happening, and with money already
sent. None of it needs a checker, an account, or the internet.

Added
- "They want more money": one tap on the reason gives the first step. Adding
  amounts is optional and shows what paying again would bring the total to.
- One case holds the requests, payments, money that came back, disputes,
  people, contacts, notes, and next step. A request never counts as paid.
  Nothing is stored unless the user saves the case.
- Contact my bank: how to find a number, words to say, and "What happened?"
  after the dialer opens. Opening the dialer is not recorded as a call.
- I'll wait: a reminder at a time the user picks, with neutral words. When it
  ends the app asks what they learned. It never treats waiting as approval.
- I already paid or shared something: choose every way the money went, and
  what was shared. The first contact shows at once. Words to say match who
  made the payment.
- Private card: new wording, a Hide button, and a second page for bank staff.
- Practice: ten made-up stories on the real screens, kept apart from real
  data, and a small comparison of two warning styles for testers.
- A summary to share, shown in full first. Names, notes and messages are left
  out unless turned on.

Changed
- Home has four actions. A saved case shows only that it exists.
- Ask someone I trust sends a short text with no details unless they are
  turned on. An answer from family is not treated as permission.
- Compare shows the old and new details side by side, masked.
- An expected payment with no reported pressure no longer gets a strong
  warning for its size alone.
- A failed or unclear check says "I can't confirm who sent this" and how to
  check another way.
- Recovery wording follows the current FTC pages. Claims about "the first
  hour" and about freezes, which had no source, are gone.
- Choices with long words wrap instead of being cut off.

Moved
- "Money I have sent", the message timeline, and recovery progress become
  cases on first start. Old copies are removed only after that is written.

Fixed
- Rows far down the More page were hard to reach with very large text.

Not verified: a real phone, TalkBack, real reminders, and a real dialer.
See docs/qa-checklist-v5.md.

## [4.0.0] — release candidate

Live family alerts. Everything in 3.1.0 is included.

Added
- Family alerts: link two phones with a code, tell the other phone you need
  help in one tap, and get STOP or a call back. Works from Help me now, the
  brake, Ask my family, and the steps after paying.
- Android checks for alerts while the app is closed. The notification has
  "Say STOP" and call buttons.
- Optional: alert without a tap at the strongest warnings. Off by default.
- Server: `/v1/family/*`, which accepts a fixed list of words and rough
  amounts, never names or messages. Optional Firebase wake-up.
- Setup guide: docs/family-alerts.md.

Fixed
- Links repair themselves if the server loses its data.

Needs the owner: a running server, and Firebase for instant alerts. Without
Firebase an alert can take 15 minutes or longer while the app is closed.
Not verified: two real phones, a deployed server, and a real push.

## [3.1.0] — release candidate

For the minute when someone is being pushed to pay, and the hours after.

Added
- "Help me now": three steps on one page (hang up, do not pay, call someone
  you know). Opens from home, a home screen button, a quick settings tile,
  a long press on the app icon, or a call warning. Notices when a call has
  ended.
- Ask my family: a short text that asks for STOP or a phone call, then tells
  you to wait for the answer. You press send in your own texting app.
- My bank's number: saved once from the card, then one tap from every
  serious warning. Costly, foreign, and impossible numbers are refused.
- First-hour help: who to call first for each way of paying, words to read
  out, and the report as plain text. Your place is kept if you leave.
- Money I have sent: adds up payments to one site or person and asks
  whether any money ever came back.
- Whole-chat check: several screenshots at once, and a view of how the chat
  moved from stranger to money. It can raise a warning, never lower one.
- A page for bank and store staff behind the private help card.

Changed
- Home starts with "Help me now". Less-used tools are under
  More, in four groups.
- Next steps are short numbered lines instead of one paragraph.
- A low result is grey with an information mark, not a green tick.
- The brake shows nothing as already chosen.

Fixed (found on a Pixel 6a)
- A clear scam no longer adds "double-check the recipient".
- An unknown number says "We know nothing about this number" when no list is
  installed, and call warnings no longer promise a check of reports.
- "Message" no longer breaks across two lines, and numbers you type are
  shown normally.

Not included: live alerts between phones, which need a server.
Not verified: the new screens on a real phone, and call warnings on a live
call.

## [3.0.0] — release candidate

Links, phone numbers, and investment platforms now have their own
checkers. Before this, they went through the message model, which called
real bank websites scams and passed fake ones.

Added
- Link check: ownership, lookalikes, hidden destinations, shorteners,
  risky endings, reported sites. Links are never opened.
- Phone number check: official listings, FTC complaint counts, faked,
  premium-rate, and one-ring numbers.
- Investment and app check, including "pay to withdraw".
- Message rules for fake trading, betting cash-outs, task jobs, wrong
  numbers, gold couriers, "safe accounts", locked accounts, recovery fees,
  and common Spanish scripts, with a short answer in Spanish.
- Official callback numbers, each read on an official page.
- Android: call warnings (off by default, never block), a check for
  screen-control apps, camera QR scanning, reading words in screenshots,
  and a "hang up first" notice when paying during a call.
- Signed safety lists with a daily build job. Inactive until the owner
  adds a key: docs/safety-lists.md.
- Backend: opt-in `/v1/link` lookup on Google Web Risk.

Changed
- Clear evidence sets a minimum warning that a low score cannot cancel.
- Results just under the warning line say "We can't tell".
- The safe-word screen cannot be captured or screen-shared.
- README and privacy policy corrected: the source is public.

Removed
- The unused hand-written Ed25519 verifier in the app.

Not verified: real phones, Play services scanning, and call warnings on a
live call. The model itself was not retrained.

## [1.1.0] — release candidate

- Redesigned home actions, read-aloud controls and bundled typefaces.
- Android share and selected-text review with an editable draft, discard and duplicate protection.
- Compare two payment requests locally and retain earlier concerns during follow-up checks.
- Ask whether verification used a supplied number or link. Preserve explicit uncertainty.
- Preview a separate note before choosing a messaging app or a saved contact.
- Fixed recovery checklist ink rendering, restored the Android wrapper and removed machine-specific files.

## [1.0.0] — 2026-12-19

Practice expanded (cloned voice, courier, recovery fee, fake
withdrawal, ordinary request; all labeled PRACTICE). QR preview:
decoded content classified and neutralized locally, never opened,
joined, called, or paid. Screenshot OCR is not included: no
reliable offline, license-compatible OCR was verified for this
build, so the option is omitted and paste remains the route.
Store/Data-safety/source-release drafts in docs/store-materials.md;
nothing published, signing gap labeled there.

## [0.8.0] — 2026-12-19

Recovery first action and "Do not send more" up front; every
external recovery fact sourced with verification date in
docs/recovery-sources.md (FTC, DOJ Elder Justice Initiative, AARP;
verified 2026-12-19). Scam Memory repeat-demand comparison in the
engine: exact, correctable facts; displayed winnings never counted
as paid; no automatic case linking.

## [0.7.0] — 2026-12-19

Trusted Circle additions: Ask for a second look (masked number,
exact editable draft, explicit action only, "Did you reach
someone?" on return, safe word as extra check only), My payment
rules in plain sentences, manual "Someone just called me" route.
Automatic call screening is not in production: unproven on real
devices, excluded from the manifest per design; manual route only.

## [0.6.0] — 2026-12-19

Payment Brake story-first flow ("What did they ask you to do?"),
context policy in the engine (reported secrecy/stay-on-call at
least L2; lie-to-bank, move-savings, gift-card codes, pay-to-unlock
L3 at any amount; already-paid second demand routes recovery-first
with "Do not send more"), combined with the amount/reversibility
level by highest. Teller Card with exact reviewed wording and a
large Close returning to the task. Callback script on the brake.

## [0.5.0] — 2026-12-19

Accessible redesign: warm-white/navy/blue/gold visual system, Lora +
DM Sans (OFL notices in app/assets/fonts), home asks "How can we
help?" with four full-width routes (about to pay / already paid /
shared a code or personal details / check a message), reading bar
(Read aloud, Text size), More grouping, account-exposure help,
Android shortcuts (Before I pay, Already paid), plain verdict labels
("No clear signs found", "Check before you act", "Stop and verify").
Detection engine and scoring unchanged. Exposure guidance source:
FTC consumer.ftc.gov, verified 2026-12-19.

## [0.4.1] — 2026-12-17

Production-readiness fixes from a full code review
(`docs/production-readiness.md`). No change to detection scores on
any evaluation set: the only engine change is an input-length cap far
above real message sizes.

### Fixed

- **Wrong AARP helpline number.** The recovery plan, incident report
  and recovery screen gave 1-888-687-2277 (AARP's general line). The
  AARP Fraud Watch Network Helpline is **1-877-908-3360**
  (Mon–Fri, 8 a.m.–8 p.m. ET).
- **Anonymous counts never reached the server.** The app sent amount
  bands (`under_100`, `1000_9999`, ...), rail names (`giftCard`,
  `cashCourier`, ...) and missing `scam_type`/`rail` fields that the
  backend schema rejects with 422, and the fire-and-forget client
  dropped every such event silently. Both sides now follow one
  contract file, `data/counters_contract.json`, enforced by
  `backend/tests/test_counters_contract.py` and
  `app/test/counters_contract_test.dart`. Amount bands are now
  `under_500` / `500_5000` / `5000_50000` / `over_50000` (local brake
  outcomes too); the backend accepts the app's own rails
  (`p2p`, `crypto_atm`, `cash_courier`, `overnight_mail`,
  `credit_card`).
- **Contradictory verdict text.** A danger or suspicious verdict from
  the wording model alone showed "No common warning signs were found"
  under a red headline. It now says the overall wording matches scam
  messages.

### Security and privacy

- Server addresses (second opinion, counts) must be **https**; plain
  http is refused except for local hosts in debug builds. Release
  builds also set `usesCleartextTraffic="false"`.
- **No Android backup or device transfer** (`allowBackup="false"` plus
  data-extraction rules): contacts and settings stay on the phone, and
  restored secure-storage values can no longer break on a new device.
- Second-opinion responses are capped at 256 KB with a read timeout.
- Backend **fails closed**: without `WIREBRAKE_API_KEYS`, authenticated
  endpoints return 503 unless `WIREBRAKE_ENV=development`.
- Backend rejects request bodies over 64 KB (413) before parsing, and
  sends `no-store`, `nosniff`, `DENY` and a deny-all CSP on every
  response.
- Family codes are stored as HMAC-SHA256 with the server secret
  `WIREBRAKE_FAMILY_CODE_PEPPER` (plain SHA-256 fallback for existing
  deployments).

### Robustness

- Engine input capped at 20,000 characters (`ScamEngine.maxInputChars`,
  same as the backend) in the engine, the text field and share intake,
  without splitting surrogate pairs. Evidence offsets stay valid.
- Share intake accepts any `text/*` type (some apps send
  `text/plain; charset=utf-8`).

### Release engineering

- Release signing from `android/key.properties` (gitignored); without
  it, Gradle warns that the build carries the debug key.
- CI: backend tests now run (`.github/workflows/ci-backend.yml`);
  engine `dart analyze`; version tags build a **signed App Bundle**
  from repository secrets, with the counts server baked in via
  `--dart-define=WIREBRAKE_COUNTERS_URL`.
- Settings hides the counts-server field when a server is built in.
- App version 0.4.1+5; `wireBrakeAppVersion` is pinned to pubspec by a
  test.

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
