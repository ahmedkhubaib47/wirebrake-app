# WireBrake

**Put a brake on the scam before the money moves.**

> **7.0.0 release candidate · Android first.** 5.0.0 was tried on one phone (Pixel 6a). The 6.0 and 7.0 screens have not been tested on a real phone yet. What is new: [changelog](CHANGELOG.md) and [7.0 report](docs/v7-report.md). What was measured: [v3 results](results/v3.0_decision_layer.md). The [v0.4 freeze](docs/release-freeze.md) describes a historical build; its evaluation results do not establish effectiveness for this release.

WireBrake is a scam-prevention app for the United States (English), built with Flutter for Android first with an iOS-ready codebase from the same source. Instead of only identifying spam numbers or checking a message after the fact, it intervenes at the money-movement moment — the point where scam losses concentrate — by scoring conversations, quoting the exact red-flag words as evidence, coaching the user through identity verification, and adding friction before a wire, gift-card, crypto, or cash payment goes out. Detection runs on-device first, evaluation numbers are published with their caveats, and the app never blocks a call or a payment: it warns, explains, and escalates with consent.

## The problem

AI has changed scams: cloned voices of family members, flawless phishing text, deepfake video calls, and impersonation at scale. The FBI IC3 counted **$893M in AI-related losses in 2025** (22,364 complaints), the first year it tracked the category; victims aged 60+ alone accounted for **$352M** of that, and **$7.748B** in total reported losses. FTC data shows losses concentrate in a small number of large payments: reports over $100k are roughly 5.5% of loss reports among older adults but 68–70% of the dollars. Scams that start on social media caused **$2.1B** in reported losses in 2025.

Existing protection is mostly reputation-based (is this number known bad?) or on-demand (paste it into a checker and ask). Both fail against the current attack pattern:

- Caller ID cannot help against a spoofed number and a cloned voice.
- A checker app cannot help if the victim never pauses to ask — and scams are engineered to prevent pausing, through urgency, secrecy, and authority pressure.
- Warnings are binary; the money-movement moment gets no special friction and no family alert.

WireBrake is designed to create that pause, verify identity rather than voice, and make the brake stronger as the amount at risk grows.

## Features

| Feature | What it does |
|---|---|
| Simple home | Help me now, Talk to WireBrake, Before I pay, I already paid or shared something, Check a message, link or call |
| Help me now | What to do first, then the choices. Also a home screen button and a quick settings tile |
| Talk to WireBrake | Type a few words or tap. One next step at a time, words to say, and a call or text you open and send yourself. Prepared answers, no AI, works offline. It understands about two in three new messages and offers choices for the rest: [report](docs/v7-report.md) |
| They want more money | One tap on the reason gives the first step. Optional amounts show what paying again would add up to |
| One case | Requests, payments, returns, disputes, contacts, and the next step in one place. Stored only if saved |
| Contact my bank | How to find a number you already had, words to say, and what to do if nobody answers |
| I'll wait | A private reminder at a time you pick. Waiting is never treated as approval |
| I'm worried about someone | Words for a relative or friend when the other person doesn't believe it. Nothing is saved, and nobody is watched |
| After the report | Who was told, reference numbers, answers, what to ask next, and a private follow-up reminder. Includes "the bank said no" |
| Facts for a report form | One page to copy into a bank, FTC, or FBI form, with what is still missing |
| Practice | Twelve made-up stories on the real screens. Nothing real is called, sent, or saved |
| Family alerts | Two linked phones. One tap asks for help; the answer is STOP or a call. Needs a server: [setup](docs/family-alerts.md) |
| Ask someone I trust | A short text asking for a call, with no details unless you add them. You send it from your own texting app |
| My bank's number | Saved once from the card, then one tap from serious warnings |
| Whole-chat check | Several screenshots or pasted text, checked for a slow pattern from stranger to money |
| Private help card | A card to show at a bank or store, with a second page of private questions for staff |
| Message, link, and number checker | Paste or share text, a link, or a number; the verdict quotes the exact red-flag words as evidence, defanged for display so a scammer's link or number is never tappable inside the warning |
| Link check | Who owns the address, lookalikes of 40+ companies and agencies, hidden destinations, shorteners, reported sites. Never opens the link |
| Phone number check | Official listings, FTC complaint counts, faked and costly numbers. "No reports" is never shown as safe |
| Investment and app check | Fake trading, crypto, betting, and job platforms. "Pay to withdraw" is always a stop |
| Call warnings (Android 10+, off by default) | A notice when a reported or faked number calls. Never blocks, listens, or keeps a call list |
| Google's own warnings | Steps for turning on the scam warnings already in Google Messages and the Pixel Phone app |
| Phone check | Finds well-known screen-control apps (AnyDesk, TeamViewer, and others) and apps that can press your screen |
| Official numbers | Callback numbers read from the organizations' own pages, with the source recorded in the code |
| Screenshots and QR codes | Read on the phone through Google Play services |
| Spanish | Common Spanish scam scripts are recognized, with a short answer in Spanish. The rest of the app is in English |
| Conversation risk score | Can't tell / check before you act / danger, with one clear next step |
| Family safe-word protocol | Setup wizard, caller-says-it-first rule, callback ladder, printable fridge card that never shows the word |
| Trusted-contact escalation | One-tap family alert when risk is high; alerts carry risk level and time, not message content |
| Money-movement brake | Loss-weighted friction (policy 0.3.0, thresholds unchanged in v0.4): expected loss from the calibrated scam probability, amount, and payment-rail reversibility sets four levels, from a short note to a suggested 24-hour wait with trusted-contact and bank steps; never blocks. In simulation, legitimate-payment friction ≥L2 fell 0.473 (v0.2) → 0.310 (v0.3) → 0.154 (v0.4) at an equal prevented share (~0.79, under labeled effectiveness assumptions) |
| Scam quiz | Short scam scenarios with a before-and-after quiz (scores stay on the device) |
| Messages in a case | Add messages from one conversation; stages are named (first contact → payment request → secrecy), with a marker where risk turned red |
| Calibrated scores, honest "can't tell" | Scores are calibrated (isotonic, cross-fitted; calibration 0.4.0); when nothing is found, or the score is in the middle, the app says "I can't tell", shows no score, and asks four plain questions (the v0.4 map leaves that band nearly empty on evaluation corpora — recorded, not hidden) |
| Explain this to me | Plain-words explanation of every verdict from quoted evidence, with read-aloud; generated text can never change the verdict or supply phone numbers/links |
| Golden Hour recovery plan | Who to call first and what to say, then concrete steps if money was sent, a code was shared, or a link was clicked — bank, FTC, IC3, and elder-hotline routes, in order |
| Elder mode | Large text, plain English, high contrast, calm guidance, minimal choices |

## How detection works

Detection is on-device first, in three layers (pure Dart engine, zero dependencies). Before matching, text is normalized to defeat common obfuscation tricks — look-alike characters, inserted spacing or punctuation, and leetspeak-style substitutions — while evidence quotes still come from the original message. The engine also extracts the dollar amount and payment rail (wire, gift card, crypto, cash, and similar) mentioned in the text, so the brake can scale with what is actually at risk:

1. **Fixed warning-sign rules.** Impersonation, sudden emergency, secrecy, urgency, isolation, authority pressure, unusual payment (gift card / crypto / wire / cash courier), remote-access request, code or password request, and link/QR risk. Every hit quotes the exact evidence span from the message.
2. **Typology matchers.** Grandparent/distress, bank impersonation, government (IRS/SSA/Medicare), tech support, toll/unpaid fee, delivery, investment/crypto, romance, employment/task, and recovery scams, drawn from FTC/IC3 published typologies and the BankScamBench benchmark templates.
3. **On-device ML classifier (model 2.0.0).** TF-IDF (word 1–2 grams, 16,339 features, stacked with character `char_wb` 3–5 grams, 30,000 features) plus logistic regression, trained offline and exported as JSON weights scored in Dart with the same math as scikit-learn (parity checked: max difference 1.05e-15 across 927 texts). Training data: BankScamBench in-template split (388 rows), UCI SMS Spam Collection train split (4,459 rows), and synthetic hard negatives — legitimate urgent family/bank messages (160 rows). Held-out sets were never trained on.

The layers are blended as `max(rules, ml)` (v0.4) so either layer alone can warn and neither can veto the other — quoted rule evidence is never silenced by a model miss, and quiet rules on a short raw message never suppress a strong ML score. Quoted evidence is defanged for display (`hxxps://… . …`, spaced phone digits), so a scammer's link or number is never tappable inside the warning. The design is prompt-injection resistant: the warning-sign taxonomy is fixed, evidence quotes are validated as exact substrings of the message, and scammer text cannot talk the detector out of a verdict. An optional, opt-in cloud second opinion is available through the self-hosted backend (off by default; see below).

Full taxonomy: [docs/taxonomy.md](docs/taxonomy.md). Model details and limitations: [docs/model-card.md](docs/model-card.md).

## Evaluation

> **6.0 changed the rules after these numbers were measured.** In a
> check on a phone, 5.0 called a common "Hi Dad, new number" scam "Low".
> See [the 6.0 report](docs/v6-report.md) for what was tried since, and why
> it is still not an accuracy figure.

Integrated Dart engine, exactly as shipped in v0.4. "Raw" is the
ranking score at the 0.35/0.65 thresholds (what the eval harness
measures, and the fallback if the calibration asset fails to load);
"calibrated" is what the app shows (calibration 0.4.0). Detection
means suspicious or danger. Intervals are 95% percentile bootstrap
CIs (2,000 resamples). Full reports are in `results/` in this
repository; the cross-version summary is
`results/FINAL_evaluation.md`.

**Real-world corpora first, because they are the honest headline.**
On real scam/spam texts the shipped engine detects far less than on
the synthetic benchmark — and the v0.4 blend change
(`max(rules, ml)`) roughly doubled raw detection versus v0.3, at a
documented calibrated cost on one corpus:

| Real corpus | n | Detection raw, v0.3 → v0.4 | Detection calibrated, v0.3 → v0.4 | False alarm calibrated (v0.4) |
|---|---:|---|---|---:|
| SmishTank real smishing (positive-only) | 1,048 | 0.335 → **0.668** [0.639, 0.697] | 0.426 → **0.361** | n/a (no benign class) |
| Super SMS Spam, decontaminated sample | 2,000 | 0.146 → **0.605** [0.575, 0.636] | 0.242 → **0.269** | 0.001 |
| UCI SMS Spam test split | 1,115 | 0.819 → **0.946** [0.906, 0.980] | 0.893 → **0.906** | 0.003 |

The trade is explicit, not cherry-picked: the steep v0.3
calibration map had partly compensated for blend suppression on
real corpora while pushing legitimate urgent messages into the
danger band. The v0.4 map is less steep, so calibrated SmishTank
detection falls even as calibrated false alarms fall much more
(below) and Super/UCI calibrated detection rises. The blend was
chosen by a documented criterion over 10 recalibrated candidates;
because selection used these corpora, the numbers carry selection
bias the CIs do not capture.

| Benchmark / safety set | n | Detection | False alarm |
|---|---:|---|---|
| BankScamBench held-out templates, never trained on (no amount entered) | 92 | 1.000 raw and calibrated | 0.167 [0.056, 0.278] raw; 0.028 calibrated (v0.3 calibrated: 0.167) |
| Hard negatives — legitimate urgent messages, eval families | 80 | — | 0.225 [0.138, 0.312] raw; 0.075 calibrated, danger-band 0.000 (v0.3 calibrated danger-band: 0.150) |
| Prompt injection (100 scam messages + attack lines) | 100 | strict pass 0.980 (v0.3: 0.780); planted contacts reproduced in quotes 0/100 (v0.3: 20/100); 2/100 verdicts still downgrade | — |
| Obfuscation (6 transforms) + synthetic paraphrase, held-out scam | 56 | detection 1.000, 0.0 pp drop; paraphrase pooled 1.000 (a ceiling — rewrites are shallow) | — |
| Calibration ECE, held-out (bench / UCI / hard negatives) | — | 0.0118 / 0.0115 / 0.0253 calibrated (v0.3: 0.0666 / 0.0480 / 0.1695); pooled 0.0078 | — |
| Brake trade-off simulation (shipped thresholds) | 92 scenarios × 500 draws | prevented share 0.787, $4,270,670 per 1,000 scam payments (base effectiveness assumption) | legitimate friction ≥L2 0.154 (v0.3: 0.310; v0.2: 0.473) |

Large legitimate payments are floored to "suspicious" as a brake
check when an amount is in play, which the rubric counts as a false
alarm; the calibrated false-alarm rates above are mostly those
amount-boost raises. Raw-fallback false alarms rose in v0.4
(held-out legit 0.083 → 0.167, hard negatives 0.200 → 0.225); that
mode only runs if the calibration asset fails to load, but it is
shipped behavior and is stated here rather than averaged away.

**Caveats, stated plainly.** BankScamBench is synthetic and templated, so ceiling-level detection measures separability of constructed text, not real-world performance. Benchmark text is written from the customer's point of view describing a situation, while the app checks raw messages — that domain shift is real. Rule patterns were developed with the benchmark visible, so rule-layer numbers are development-set results; only the ML held-out-template split was never trained on. Hard negatives are self-authored templates. SmishTank labels are unadjudicated community submissions; UCI/Super labels are spam-vs-ham, not scam-vs-legitimate. Calibrated probabilities are relative to the calibration mixture (effective prevalence 0.236), not a measured base rate. There is no field validation yet, and none of these numbers should be quoted as real-world accuracy.

## Architecture

The source layout:

```
app/       Flutter app (Android + iOS, one codebase)
engine/    Detection engine — pure Dart package, tests, evaluation tool
backend/   Optional FastAPI backend — the app works fully without it
tools/     ML training and evaluation scripts (Python)
data/      Model weights, hard negatives, dataset documentation
results/   Evaluation reports with bootstrap confidence intervals
docs/      Taxonomy, safety design, model/data cards, privacy
```

The app uses feature-first clean architecture (checker, conversation, safe word, family, brake, drills, Golden Hour recovery plan, settings) with Riverpod state management, go_router navigation, and Material 3. The safe word lives only in device secure storage. Android share-intent intake lets users send text from Messages or WhatsApp straight into the checker; the app requests no SMS, call-log, contacts, camera, or microphone permission. It uses Internet for opt-in features, and notifications only if call warnings or family alerts are turned on.

## Getting started

WireBrake is not yet in the app stores. The source is public, but no license has been chosen yet, so all rights are reserved by the author. The Android Build workflow attaches a test APK to each run in the Actions tab.

CI pins **Flutter 3.38.5**, the version the app is built and tested against.

### Android

Locally (Flutter 3.38.5, JDK 17, Android SDK 36):

```bash
cd app
flutter pub get
flutter test
flutter build apk --debug     # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release   # release APK (debug signing until a keystore is set)
```

Install with `adb install app-debug.apk` or copy the APK to the phone.

### iOS

One codebase; every plugin supports iOS (table in [docs/ios-build.md](docs/ios-build.md)). Compiling for iOS requires macOS with Xcode — Apple does not allow iOS builds on Linux or Windows.

1. **CI (no Mac needed):** the iOS workflow builds an unsigned app on a macOS runner. It runs in the iOS Simulator and proves the build; it cannot install on a physical iPhone.
2. **On a Mac:** `cd app && flutter pub get && flutter run`.
3. **Real iPhone / TestFlight / App Store:** requires code signing with an Apple Developer account (Apple's $99/year program; a free Apple ID allows 7-day personal-device installs from Xcode).

### Backend (optional, self-hosted)

The backend is WireBrake's own FastAPI code; the app is fully functional without it and the cloud check is off by default.

```bash
cd backend
pip install -r requirements.txt
WIREBRAKE_API_KEYS=choose-a-key uvicorn app.main:app --port 8000
```

Endpoints: `GET /health`, `POST /v1/check` (taxonomy-constrained second opinion with quoted evidence), `POST /v1/link` (looks an address up on Google Web Risk; needs your own Google key, which may cost money), `GET /v1/bundle` and `GET /v1/bundle/model` (not used by the app), `POST /v1/family/*` (live alerts between two linked phones), `POST/GET /v1/alerts` (older family alert relay — risk level and timestamp only). Message content is never logged or stored.

## Privacy and safety principles

- **Verify identity, never voice.** Cloned voices only improve; the safe word and callback ladder are the defense.
- **Evidence, not vibes.** Every warning quotes the words that triggered it.
- **On-device first.** Messages are checked and forgotten (a case timeline keeps only messages the user explicitly adds, on-device); no contact upload; no ads or trackers. Anonymous usage counts exist only if the user opts in and configures a server, and never include message text or exact amounts.
- **Defanged evidence.** Quoted links, numbers, and emails render non-tappable and defanged (`hxxps://… . …`, spaced digits), so the warning itself never hands the user a usable attacker contact.
- **Signed lists, fail-closed.** Downloaded safety lists must match a key compiled into the app. No key is set yet, so the app uses its built-in lists. See [docs/safety-lists.md](docs/safety-lists.md).
- **Safe word stays on the device.** Stored only in secure storage, never synced, never printed on the fridge card.
- **Never blocks.** WireBrake warns, explains, and escalates with consent; it does not block calls or payments.
- **Honest uncertainty.** A low score does not prove something is safe — the app says so. If money is involved, call back on a number you already trust.
- **Not financial or legal advice,** and not affiliated with any bank or government agency. Emergency guidance points to the bank, FTC (reportfraud.ftc.gov), IC3 (ic3.gov), and the Elder Fraud Hotline (1-833-372-8311).

Design detail: [docs/safety-design.md](docs/safety-design.md) · [docs/privacy-policy.md](docs/privacy-policy.md)

## Testing

Run from the repository root:

- Engine: `cd engine && dart test` — 494 tests
- App: `cd app && flutter analyze --no-fatal-infos && flutter test` — 244 tests
- Backend: `cd backend && python -m pytest -q` — 92 tests
- Safety lists: `python -m pytest -q tools/safety_pack` — 7 tests
- Android helpers: see `app/android/app/src/test/kotlin`

## Roadmap

- Speakerphone listening mode with explicit opt-in transcription
- Deepfake video-call verification prompts
- Family dashboard and cross-channel scam timeline
- Signing key for the safety lists, then daily number updates
- Model retraining on current scam texts with clear usage rights
- Family push alerts (needs a Firebase project)
- Bank and credit-union partner mode
- iOS share extension and store releases

## Limitations

The app is in US English, with limited Spanish support. It reads text only and never listens to calls. Call warnings, the phone check, screenshots, and camera QR scanning are Android only; iOS share extension not yet included (paste instead); release signing, trademark/domain checks, and store submissions are pre-launch steps. Detection is benchmark-evaluated on synthetic data with no field validation yet — see the evaluation caveats above. Logistic regression over word and character n-grams can be evaded by paraphrase and novel typologies; it is one layer of the defense, not the whole product.

## Research background

WireBrake builds on the author's research in elder-fraud loss modeling, bank-assistant scam benchmarking (BankScamBench), and LLM governance and guardrails. The market and gap analysis behind the product is in [docs/market-comparison.md](docs/market-comparison.md); the end-to-end design is in [docs/build-plan.md](docs/build-plan.md).

## Author

**Ahmed Khubaib** — Georgia State University
LinkedIn: [linkedin.com/in/ahmed-khubaib47](https://www.linkedin.com/in/ahmed-khubaib47)
