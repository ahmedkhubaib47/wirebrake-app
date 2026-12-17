# "Explain this to me" — design and honest status

## What ships in v0.2

- `ExplainService` (lib/core/services/explain_service.dart) with two
  implementations:
  - `TemplateExplainer`: one fixed plain sentence per engine warning-sign
    ID (all 11 `SignalType` values; a unit test asserts coverage) plus a
    fixed next-step list with stable IDs. Always available, fully offline.
    This is the explanation users actually get today.
  - `OnDeviceExplainer`: calls the `wirebrake/genai` method channel and
    strictly validates any model output, falling back to templates on any
    failure.
- Read-aloud via `flutter_tts` (speaker button on the verdict screen),
  with graceful failure when no speech engine exists.

## ML Kit GenAI status (checked 2026-12-16)

Checked against the ML Kit documentation
(developers.google.com/ml-kit/genai/prompt/android/get-started):

- Dependency: `com.google.mlkit:genai-prompt:1.0.0`
  (`Generation.getClient()`, `checkStatus()`, `generateContent(...)`).
- Requires Android API 26+ and an AICore / Gemini Nano capable device;
  most phones in the field cannot run it.
- WireBrake's `minSdk` is 24, deliberately, so older phones keep working.
  Raising it for an optional explainer would cut off part of the audience
  the app exists for.

Decision: the Android bridge (`GenAiBridge.kt`) is implemented against
the channel contract and reports the model as unavailable; no ML Kit
dependency is bundled yet, and no claim of on-device AI explanation is
made in the UI. The bridge file documents the exact steps to enable the
real model later. When enabled, the Dart-side validation below already
constrains it.

## Injection resistance

- The verdict comes from the engine and is never changed by an explainer;
  `Explanation.verdict` is copied from the input, and model output
  claiming a different verdict is rejected.
- A model receives structured input only: verdict, warning-sign IDs,
  quoted evidence, scam type. The message text is never sent to the model.
- Model output is untrusted JSON, validated strictly: sign IDs must be a
  subset of the engine's signs, quotes must be exact substrings of the
  message, next-step IDs must come from the fixed list (wording always
  from the app), length caps apply, and any phone/link/email pattern in a
  sentence rejects the whole output.
- Any violation, timeout, or unavailability falls back to templates.

Unit tests (test/explain_test.dart) cover: attack text in the message
cannot lower the verdict, injected phone/link/email in model output is
rejected, invalid sign IDs and non-exact quotes are rejected, and the
template covers every engine sign ID.

## Related note

Recovery referral wording for Give an Hour is recorded in
`data/recovery_steps.json` as "wording approval pending"; it is not
shown in the app and no endorsement is claimed.
