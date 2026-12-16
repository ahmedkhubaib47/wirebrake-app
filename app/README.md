# WireBrake app

Put a brake on the scam before the money moves.

Flutter frontend for WireBrake, a US English-only, elder-first scam-prevention
app. All checking happens on the device using the `wirebrake_engine` package
in `../engine`. Checked messages are not stored. The family safe word is kept
only in the device secure storage and never leaves the phone.

## Run

```sh
flutter pub get
flutter run
flutter test
```

Android is the primary target (applicationId `com.wirebrake.app`, minSdk 24).
The iOS Runner project is included; building for iOS requires macOS with Xcode.

## Honest limits

WireBrake can be wrong. A low-risk result does not prove a message is safe,
and a warning does not prove it is a scam. It never blocks calls or payments;
it explains warning signs and suggests a safer next step.
