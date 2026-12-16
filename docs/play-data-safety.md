# Google Play Data Safety Notes (draft)

- Data collected: none by default. Optional cloud check transmits user-provided text for analysis only (user-initiated, not stored) — declare as "data shared/collected: user content, optional, for app functionality, not stored" if that feature ships enabled.
- Data shared with third parties: none.
- Encryption in transit: yes (HTTPS) for optional features.
- Data deletion: in-app delete-all; no account exists to delete.
- Permissions: INTERNET, POST_NOTIFICATIONS (optional). No SMS/call-log/contacts/microphone.
- Financial features declaration: WireBrake does not provide financial services, move money, or access accounts; it is a consumer-protection education/detection tool. Complete the Play financial-features declaration accordingly and review policy before submission.
- Target audience: adults, including older adults; not directed at children.
