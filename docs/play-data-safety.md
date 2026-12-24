# Google Play Data Safety Notes (draft)

- Data collected: none by default. Optional cloud check transmits user-provided text for analysis only (user-initiated, not stored) — declare as "data shared/collected: user content, optional, for app functionality, not stored" if that feature ships enabled.
- Data shared with third parties: none.
- Encryption in transit: yes (HTTPS) for optional features.
- Data deletion: in-app delete-all; no account exists to delete.
- Optional anonymous counts (off by default): declare "App activity > App interactions" as collected, optional, for analytics, not linked to the user, not shared, encrypted in transit, deleted after 7 days in raw form (daily totals kept). Fields: event type, friction level, scam type, amount band, payment rail, outcome, app/policy version, date.
- Family alerts (off until the user links a phone; needs a server): declare "App activity > Other actions" as collected, optional, for app functionality, encrypted in transit, deletable in the app. Fields: random phone ids, alert word, amount range, way of paying, time. With Firebase set up, also declare "Device or other IDs" (push address). Check the current form wording before submitting.
- Permissions: INTERNET, ACCESS_NETWORK_STATE and RECEIVE_BOOT_COMPLETED (family alert check), and POST_NOTIFICATIONS (asked only when call warnings are turned on or a phone is linked). Firebase Messaging adds WAKE_LOCK and its own receive permission. No SMS, call-log, contacts, camera, microphone, or location.
- Kept on the phone only, never sent: trusted contacts, the user's bank phone number, the "Money I have sent" list, saved cases, recovery progress.
- Backup: the app opts out of Android backup and device transfer (allowBackup=false plus data extraction rules).
- Financial features declaration: WireBrake does not provide financial services, move money, or access accounts; it is a consumer-protection education/detection tool. Complete the Play financial-features declaration accordingly and review policy before submission.
- Target audience: adults, including older adults; not directed at children.
