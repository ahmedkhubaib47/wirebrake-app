# WireBrake 5.0 report

Everything here uses made-up details. The pictures were made by running the
app's screens in a desktop browser, not on a phone.

## Starting point

- Based on 4.0.0 (`717cc5d`). 4.0 already had Help me now, the payment
  review, recovery steps, a money list, compare, a help card, saved bank
  numbers, and family alerts. Each kept its own facts, so people typed the
  same thing more than once.
- The 4.0 screen tests were run first: 200 of 202 passed. One failure was
  real (rows far down More were hard to reach at 2x text) and is fixed. The
  other is a limit of the test setup described below.

## Where the old tools went

| In 4.0 | In 5.0 |
|---|---|
| Help me now (three steps) | Help me now: what to do, then They want more money, I already paid, Show bank staff |
| I'm about to pay | Before I pay, with Review a payment, compare, look back, wait |
| I already paid; I shared a code | I already paid or shared something. The step-by-step plan is one tap further |
| Money I have sent, Case timeline, recovery progress | One case. Old records move on first start |
| Private help card | New words, Hide, staff page |
| Ask my family | Short text without details unless turned on |
| Practice drills | Practice stories. The drills are now "Scam quiz" |
| Checkers | Unchanged results, plus "I can't confirm who sent this" and what to do |

New code is mainly in `app/lib/features/cases`, `app/lib/features/practice`,
and `engine/lib/src` (`case_file`, `guidance`, `recovery_routes`,
`evaluation`, `case_summary`). The advice in `guidance.dart` cannot receive
a classifier score.

## What needs what

| Works with no internet and no checker | Needs a service | Not tested |
|---|---|---|
| Help me now, They want more money, case and totals, private card, contact steps and scripts, wait plan, recovery routes, summary, practice | Family alerts (server; Firebase for instant), online second opinion, list downloads, web pages | Any real phone, TalkBack, a real dialer or texting app, a real reminder, update over an installed copy, iPhone |

## Checks run

| Check | Result |
|---|---|
| Engine: `cd engine && dart test` | 494 passed |
| App screens and storage: `cd app && flutter test` | 243 of 244 passed in the browser setup |
| Backend: `cd backend && python -m pytest -q` | 92 passed |
| Safety lists: `python -m pytest -q tools/safety_pack` | 7 passed |
| Static analysis, engine and app | no issues |
| Android Kotlin | compiles against the Android 36 interfaces; helper checks pass |
| Debug APK | not built |

The build machine could not download Flutter or the Android tools, so the
app tests ran in Chrome with Flutter's own test library compiled for the
web. The one failure, "without a native side every phone check is
unavailable", depends on a reply that this setup never sends. Run
`flutter test` on a normal machine before relying on these counts.

## Build it on Windows (PowerShell)

Needs Git, Flutter 3.38.5, JDK 17, and Android SDK 36. Check with
`flutter doctor`.

```powershell
git clone -b v5 "$HOME\Downloads\WireBrake-v5.0.bundle" wirebrake-v5
cd wirebrake-v5\app
flutter pub get
flutter test
flutter build apk --debug
Get-FileHash build\app\outputs\flutter-apk\app-debug.apk -Algorithm SHA256
```

### Before putting it on the Pixel

The package is `com.wirebrake.app`, version 5.0.0 (15). Android accepts it as
an update only if it is signed with the same key as the installed copy.
Copies from GitHub Actions are signed with a new temporary key each run, so
**a refusal is likely**. Compare first:

```powershell
adb devices
adb shell dumpsys package com.wirebrake.app | Select-String "versionName|versionCode"
$path = (adb shell pm path com.wirebrake.app) -replace "package:", ""
adb pull $path.Trim() installed.apk
$signer = Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Recurse -Filter apksigner.bat | Select-Object -Last 1
& $signer.FullName verify --print-certs installed.apk
& $signer.FullName verify --print-certs build\app\outputs\flutter-apk\app-debug.apk
```

If the two SHA-256 certificate lines match:

```powershell
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

If they differ, do not uninstall: that erases the saved word, contacts, and
lists. Build a test copy that sits beside the installed app instead:

```powershell
$env:WIREBRAKE_TEST_COPY = "1"
flutter build apk --debug
adb install build\app\outputs\flutter-apk\app-debug.apk
Remove-Item Env:WIREBRAKE_TEST_COPY
```

The test copy is `com.wirebrake.app.test` and starts empty. This option has
not been built yet either.

## Walkthrough (simulated)

A withdrawal fee:

![The withdrawal fee](images/v5/1-withdrawal-fee.png)

An expected payment, the control case:

![Tuition instalments](images/v5/2-tuition.png)

The private card:

![Private card](images/v5/3-private-card.png)

Calling back independently:

![Independent callback](images/v5/4-independent-callback.png)

After paying and sharing a code:

![After paying](images/v5/5-after-paying.png)

Home and Help me now:

![Home and help](images/v5/6-home-and-help.png)

## Privacy limits

- An unsaved case is lost when the app closes. That is on purpose.
- Private screens are kept out of screenshots on Android. They can still be
  seen by someone nearby, by a camera, or by some screen sharing.
- A summary that was shared, copied, or printed is out of WireBrake's hands.
- Someone who can unlock the phone can open a saved case.

## With every checker off

In `app/test/v5_acceptance_test.dart`, "the whole demo journey" and "release
test" replace the checker with one that always fails and use no network. A
person can still:

1. **Interrupt a payment.** Before I pay, I'll wait, Tomorrow at 10 AM.
2. **Check independently.** Help me now, Contact my bank: where to find a
   number, what to say, and another way if nobody answers.
3. **Ask privately for help.** Help me now, Show bank staff, then Hide.
4. **Start recovery.** I already paid or shared something, choose how, and
   see who to contact and what to say.

See also the [checklist and known issues](qa-checklist-v5.md) and the
[evaluation protocol](evaluation-protocol.md).
