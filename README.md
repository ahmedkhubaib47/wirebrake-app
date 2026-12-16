# WireBrake

**Put a brake on the scam before the money moves.**

[![Android Build](https://github.com/ahmedkhubaib47/wirebrake/actions/workflows/ci-android.yml/badge.svg)](https://github.com/ahmedkhubaib47/wirebrake/actions/workflows/ci-android.yml)
[![iOS Build](https://github.com/ahmedkhubaib47/wirebrake/actions/workflows/ci-ios.yml/badge.svg)](https://github.com/ahmedkhubaib47/wirebrake/actions/workflows/ci-ios.yml)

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
| Message, link, and number checker | Paste or share text, a link, or a number; the verdict quotes the exact red-flag words as evidence |
| Conversation risk score | Traffic-light escalation (safe / suspicious / danger) with one clear next step |
| Family safe-word protocol | Setup wizard, caller-says-it-first rule, callback ladder, printable fridge card that never shows the word |
| Trusted-contact escalation | One-tap family alert when risk is high; alerts carry risk level and time, not message content |
| Money-movement brake | Friction checklist and cooling-off timer before wire, gift-card, crypto, or cash-courier payments; stronger intervention for larger amounts |
| Practice drills | Rehearse scam scenarios before a real attack, clearly labeled as practice |
| Recovery playbooks | Concrete steps if money was sent, a code was shared, or a link was clicked — bank, FTC, IC3, and elder-hotline routes |
| Elder mode | Large text, plain English, high contrast, calm guidance, minimal choices |

## How detection works

Detection is on-device first, in three layers (`engine/`, pure Dart, zero dependencies):

1. **Fixed warning-sign rules.** Impersonation, sudden emergency, secrecy, urgency, isolation, authority pressure, unusual payment (gift card / crypto / wire / cash courier), remote-access request, code or password request, and link/QR risk. Every hit quotes the exact evidence span from the message.
2. **Typology matchers.** Grandparent/distress, bank impersonation, government (IRS/SSA/Medicare), tech support, toll/unpaid fee, delivery, investment/crypto, romance, employment/task, and recovery scams, drawn from FTC/IC3 published typologies and the BankScamBench benchmark templates.
3. **On-device ML classifier.** TF-IDF (word 1–2 grams, 16,339 features) plus logistic regression, trained offline and exported as JSON weights scored in Dart with the same math as scikit-learn (parity checked: max difference 4.4e-16 across 924 texts). Training data: BankScamBench in-template split (388 rows), UCI SMS Spam Collection train split (4,459 rows), and synthetic hard negatives — legitimate urgent family/bank messages (160 rows). Held-out sets were never trained on.

The layers are blended so ML can raise a score but never veto quoted rule evidence. The design is prompt-injection resistant: the warning-sign taxonomy is fixed, evidence quotes are validated as exact substrings of the message, and scammer text cannot talk the detector out of a verdict. An optional, opt-in cloud second opinion is available through the self-hosted backend (off by default; see below).

Full taxonomy: [docs/taxonomy.md](docs/taxonomy.md). Model details and limitations: [docs/model-card.md](docs/model-card.md).

## Evaluation

Integrated Dart engine, exactly as shipped ([results/engine_evaluation.md](results/engine_evaluation.md)). Detection means suspicious or danger; loss-weighted prevention credits danger at 1.0 and suspicious at 0.5 of synthetic potential loss. Intervals are 95% percentile bootstrap CIs (2,000 resamples).

| Evaluation set | n | Detection | False alarm | Loss-weighted prevention |
|---|---:|---:|---:|---:|
| BankScamBench held-out templates, never trained on (no amount entered) | 92 | 1.000 [1.000, 1.000] | 0.056 [0.000, 0.143] | 0.911 [0.792, 0.996] |
| BankScamBench held-out templates (amount entered) | 92 | 1.000 [1.000, 1.000] | 0.222 [0.094, 0.368] | 0.978 [0.940, 1.000] |
| Hard negatives — legitimate urgent messages, eval families | 80 | — | 0.125 [0.063, 0.200] | — |
| UCI SMS Spam test split, ML model alone | 1,115 | 0.940 | 0.016 | — (AUC 0.984) |

The higher false-alarm rate when an amount is entered is by design: large legitimate payments are floored to "suspicious" as a brake check, which the rubric counts as a false alarm.

**Caveats, stated plainly.** BankScamBench is synthetic and templated, so ceiling-level detection measures separability of constructed text, not real-world performance. Benchmark text is written from the customer's point of view describing a situation, while the app checks raw messages — that domain shift is real. Rule patterns were developed with the benchmark visible, so rule-layer numbers are development-set results; only the ML held-out-template split was never trained on. Hard negatives are self-authored templates. There is no field validation yet, and these numbers should not be quoted as real-world accuracy.

## Architecture

```
app/       Flutter app (Android + iOS, one codebase)
engine/    Detection engine — pure Dart package, tests, evaluation tool
backend/   Optional FastAPI backend — the app works fully without it
tools/     ML training and evaluation scripts (Python)
data/      Model weights, hard negatives, dataset documentation
results/   Evaluation reports with bootstrap confidence intervals
docs/      Taxonomy, safety design, model/data cards, privacy, CI workflows
```

The app uses feature-first clean architecture (checker, conversation, safe word, family, brake, drills, recovery, settings) with Riverpod state management, go_router navigation, and Material 3. The safe word lives only in device secure storage. Android share-intent intake lets users send text from Messages or WhatsApp straight into the checker; v1 requests no call-log or SMS-read permissions.

## Getting started

CI pins **Flutter 3.38.5**, the version the app is built and tested against.

### Android

Via CI (no local toolchain needed): the Android workflow runs engine tests, app analysis and tests, then builds debug and release APKs. Download the **WireBrake-APKs** artifact from the [Actions tab](https://github.com/ahmedkhubaib47/wirebrake/actions) and install the APK on the phone.

Locally (Flutter 3.38.5, JDK 17, Android SDK 35):

```bash
cd app
flutter pub get
flutter test
flutter build apk --debug     # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release   # release APK (debug signing until a keystore is set)
```

Install with `adb install app-debug.apk` or copy the APK to the phone.

### iOS

One codebase; every plugin supports iOS (table in [docs/ios-build.md](docs/ios-build.md)). Compiling for iOS requires macOS with Xcode — Apple does not allow iOS builds on Linux or Windows. Free routes:

1. **GitHub Actions (no Mac needed):** the iOS workflow builds an unsigned app on a macOS runner; download the **WireBrake-iOS-unsigned** artifact from the Actions tab. It runs in the iOS Simulator and proves the build; it cannot install on a physical iPhone.
2. **On a Mac:** `cd app && flutter pub get && flutter run`.
3. **Real iPhone / TestFlight / App Store:** requires code signing with an Apple Developer account (Apple's $99/year program; a free Apple ID allows 7-day personal-device installs from Xcode).

### Backend (optional, self-hosted)

No paid service or API key is used anywhere in WireBrake. The backend is this repository's own FastAPI code; the app is fully functional without it and the cloud check is off by default.

```bash
cd backend
pip install -r requirements.txt
WIREBRAKE_API_KEYS=choose-a-key uvicorn app.main:app --port 8000
```

Endpoints: `GET /health`, `POST /v1/check` (taxonomy-constrained second opinion with quoted evidence), `GET /v1/bundle` and `GET /v1/bundle/model` (typology/model updates), `POST/GET /v1/alerts` (family alert relay — risk level and timestamp only). Message content is never logged or stored. See [backend/README.md](backend/README.md).

## Privacy and safety principles

- **Verify identity, never voice.** Cloned voices only improve; the safe word and callback ladder are the defense.
- **Evidence, not vibes.** Every warning quotes the words that triggered it.
- **On-device first.** Messages are checked and forgotten; no contact upload; no ads or trackers.
- **Safe word stays on the device.** Stored only in secure storage, never synced, never printed on the fridge card.
- **Never blocks.** WireBrake warns, explains, and escalates with consent; it does not block calls or payments.
- **Honest uncertainty.** A low score does not prove something is safe — the app says so. If money is involved, call back on a number you already trust.
- **Not financial or legal advice,** and not affiliated with any bank or government agency. Emergency guidance points to the bank, FTC (reportfraud.ftc.gov), IC3 (ic3.gov), and the Elder Fraud Hotline (1-833-372-8311).

Design detail: [docs/safety-design.md](docs/safety-design.md) · [docs/privacy-policy.md](docs/privacy-policy.md)

## Testing

- Engine: 84 Dart tests — `cd engine && dart test`
- App: 38 Flutter tests, analyzer clean — `cd app && flutter analyze --no-fatal-infos && flutter test`
- Backend: 29 pytest tests — `cd backend && python -m pytest -q`

## Roadmap

- Speakerphone listening mode with explicit opt-in transcription
- Deepfake video-call verification prompts
- Family dashboard and cross-channel scam timeline
- Signed typology/model auto-updates
- Bank and credit-union partner mode
- iOS share extension and store releases

## Limitations

US English only; text-only in v1 (no voice or caller-ID analysis); iOS share extension not yet included (paste instead); release signing, trademark/domain checks, and store submissions are pre-launch steps. Detection is benchmark-evaluated on synthetic data with no field validation yet — see the evaluation caveats above. Logistic regression over word n-grams can be evaded by paraphrase and novel typologies; it is one layer of the defense, not the whole product.

## Research background

WireBrake builds on the author's research in elder-fraud loss modeling, bank-assistant scam benchmarking (BankScamBench), and LLM governance and guardrails. The market and gap analysis behind the product is in [docs/market-comparison.md](docs/market-comparison.md); the end-to-end design is in [docs/build-plan.md](docs/build-plan.md).

## Author

**Ahmed Khubaib** — Georgia State University
LinkedIn: [linkedin.com/in/ahmed-khubaib47](https://www.linkedin.com/in/ahmed-khubaib47)
