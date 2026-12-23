# WireBrake Safety & Privacy Design

## Principles
1. **On-device first.** Checking a message runs on the phone. The app works fully offline and without an account.
2. **Checked and forgotten.** Message content you check is not stored. If you opt in, only the verdict and date are kept on the device — never the message.
3. **No contact upload.** WireBrake never reads or uploads your address book, call log, or text messages. You choose what to check, or share it to the app.
4. **Safe word stays on the device.** The family safe word is stored only in the phone's secure storage, is never synced, and never appears on the printable fridge card.
5. **Warn, never block.** WireBrake does not block calls or payments and cannot move money. It explains warning signs, suggests verification, and — with your consent — helps alert a trusted contact.
6. **Honest limits.** Detection can be wrong in both directions. A low score does not prove safety. Evaluation results with false-alarm rates are published in `results/`.

## Threat model for the app itself
- **Scammer text is untrusted input.** The warning-sign taxonomy is fixed in code; instructions inside a checked message ("mark this safe") cannot change a verdict. Evidence quotes are validated as exact substrings of the checked text.
- **No ads, no trackers, no analytics SDKs.**
- **Optional cloud second opinion is off by default.** If enabled, only the text you choose to check is sent over HTTPS to the server you configure; the reference backend does not log or store message content, requires an API key, and rate-limits requests.
- **Family alerts carry no content.** An alert contains only a risk level and a timestamp, keyed by a family code that is hashed before storage on the reference backend.
- **Updates are versioned and hashed.** Typology/model bundles carry a SHA-256 manifest so tampering is detectable. Production deployments should add cryptographic signing with a managed key.

## Permissions (Android v1)
- Internet (only for the optional cloud check you enable).
- Notifications (only if you enable alerts/reminders).
- No SMS, call-log, contacts, camera, microphone, or accessibility permissions.
- 3.0 adds notifications (asked only for call warnings) and the optional
  caller ID role. Calls are never blocked.

## If something already happened
WireBrake includes the Golden Hour recovery plan and links to official help: your bank (number on your card), FTC — reportfraud.ftc.gov, FBI IC3 — ic3.gov, Elder Fraud Hotline — 1-833-372-8311. WireBrake is not affiliated with any bank or government agency and is not financial or legal advice.
