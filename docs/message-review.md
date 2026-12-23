# WireBrake 1.1 · Private test plan

**Goal** Help someone who is being coached through a payment interrupt the conversation, check changed instructions and get independent help. The home screen also keeps recovery and code exposure one tap away.

## What changed

On Android, select text in WhatsApp or Messages and use the system share sheet or selected-text menu if the source app offers it. Choose WireBrake. Where only Forward is available, copy the message and use Check a message → Paste. On iOS use copy and paste. No inbox access, automated forwarding or WhatsApp account connection is needed.

The draft is editable. Remove passwords, codes and identifying details before checking. Incoming text stays out of navigation URLs. Discard closes the draft. It does not erase the source chat or clipboard. A case saved deliberately, optional verdict history and separately enabled services have their own storage and privacy behavior. A note shared outside WireBrake is subject to the receiving app’s privacy practices.

A follow-up inherits a reminder when the earlier result warrants review. An earlier concern or reliance on a supplied contact sets a minimum brake level of two. Use a new check for an unrelated conversation. Comparison extracts supported US formats and reports changed, added or missing fields. It cannot determine ownership or detect every change. No differences and low scores never authenticate the sender.

## Test with fictional data only

| Scenario | Action | Expected behavior |
| --- | --- | --- |
| WhatsApp cold start | Close WireBrake, then share “Buy gift cards for Alice” | Editable review. No automatic send or check. Discard returns home. |
| Messages while open | Start another task, share a message, then share another before checking | First draft remains. Finish it and reshare the next message. |
| Source app hides Share | Use Copy, then Paste inside the checker | Text appears only after the explicit action. |
| Changed invoice | Compare “Wire $450 to account ending 4567” and “Wire $950 to account ending 8899” | Both amount and ending change. No clickable account details. |
| Ordinary reminder | Compare the same rent reminder twice | No differences. No claim of identity or safety. |
| Continued coaching | Check a gift card demand, then use Check a follow-up with “Thanks for your help” | Earlier concern persists even with a low follow-up result. |
| Supplied callback | In the payment questions select Unsure, then Yes for a number they gave you | Visible selection, independent callback prompt and at least level two. |
| Second look | Review a separate note, cancel, then open the chooser | Cancel sends nothing. The original message is never appended automatically. Verify recipient before sending. |
| Already paid | Open recovery, choose a payment type, mark a step done | Relevant checklist, recovery scam warning and working step controls. |
| Device limits | Test offline, large text, TalkBack, background return, rotation and revoked chooser | Actions remain reachable. No replay of discarded drafts. Record OS and messaging app versions. |

## Reproduce

Use a clean checkout, Flutter 3.38.5 as in Android CI, Java 17, Android SDK platforms 34–36, build tools 35.0.0, NDK 28.2.13676358 and CMake 3.22.1. The wrapper downloads Gradle 8.14 and checks its SHA-256. Run from the repository root.

```sh
(cd engine && dart pub get && dart test)
(cd app && flutter pub get && flutter analyze --no-fatal-infos && flutter test)
(cd app && flutter build apk --debug --target-platform android-arm64)
```

Kotlin input checks have standalone commands in app/android/app/src/test/kotlin/com/wirebrake/app/SharedTextChecks.kt. The existing Android workflow can also be run manually. Keep signing keys outside version control.

## Release criteria

Before a pilot, run the matrix on two physical Android versions including one below 13. Check that no draft is exposed in Recents, crash reporting or logs. Verify real chooser cancellation and text selection in both messaging apps. Retest accessibility with older adults using consented fictional scenarios. Stop the pilot for accidental sends, private text disclosure, false assurance or an unreachable recovery action.

For a study, compare the original and revised flows on matched scenarios with randomized order. Predefine the primary measure as independent verification before simulated payment. Track false alarms on ordinary requests, task time, accessibility failures and accidental disclosure separately. Report sample sizes and uncertainty. Automated checks establish implementation behavior only. They do not establish prevented losses, detection accuracy or research novelty.
