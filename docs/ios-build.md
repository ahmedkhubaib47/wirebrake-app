# Building WireBrake for iOS

WireBrake is one Flutter codebase for Android and iOS. The `app/ios/`
project is complete (Runner target, Podfile, assets, launch screen).
**Compiling for iOS requires macOS with Xcode** — Apple does not allow
iOS builds on Linux or Windows. There are three free ways to build, and
one paid step only if you want to distribute through Apple.

No paid API or service is used anywhere in WireBrake. The backend is
this repository's own code, and the app works fully without it.

## Plugin iOS support

Every dependency supports iOS; no Android-only plugin is used:

| Package | Purpose | iOS implementation |
|---|---|---|
| flutter_riverpod | state management | pure Dart |
| go_router | navigation | pure Dart |
| flutter_secure_storage | safe-word storage | iOS Keychain |
| shared_preferences | settings | NSUserDefaults |
| share_plus | share sheet (fridge card, alerts) | UIActivityViewController |
| url_launcher | tel:/sms:/https links | UIApplication openURL |
| intl | formatting | pure Dart |
| wirebrake_engine | detection engine | pure Dart (this repo) |

Minimum iOS version: 13.0 (see `app/ios/Podfile`).

## Option A — GitHub Actions (free, no Mac needed)

This repository is public, and GitHub Actions standard macOS runners
are free for public repositories.

1. Copy `docs/ci-ios.yml` to `.github/workflows/ci-ios.yml` and push.
2. On GitHub, open the repository → **Actions** tab → **iOS Build** →
   **Run workflow** (or just push a change under `app/`).
3. When the run finishes, open it and download the
   **WireBrake-iOS-unsigned** artifact.

The artifact is an unsigned `Runner.app`. It runs in the iOS Simulator
on a Mac and proves the iOS build compiles and passes tests. Unsigned
builds **cannot** be installed on a physical iPhone — Apple requires
code signing for that (Option C).

## Option B — Build on a Mac you have access to

```bash
cd app
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release --no-codesign   # compile check
flutter run                                 # simulator or signed device
```

## Option C — Install on a real iPhone / TestFlight / App Store

This requires an **Apple Developer Program** membership (Apple's fee,
currently $99/year — the only paid item in the whole project, and only
needed for distribution) for code signing:

1. Enroll at developer.apple.com and create an App ID for
   `com.wirebrake.app`.
2. In Xcode (on a Mac), open `app/ios/Runner.xcworkspace`, select the
   Runner target → Signing & Capabilities → choose your team.
3. Archive and upload to App Store Connect for TestFlight, or run
   directly on your iPhone from Xcode (a free Apple ID also allows
   7-day on-device installs for personal testing, without the paid
   program).

Codemagic alternative: Codemagic offers a free tier with macOS build
minutes and can sign + upload to TestFlight if you connect an Apple
Developer account. It is optional; GitHub Actions above covers
unsigned builds for free.

## Share extension note

Android receives shared text through the share sheet (implemented).
iOS share extensions require a separate Xcode target with an App Group;
that target is not included in v1. On iOS, users paste the message into
the checker instead. Adding the extension is a roadmap item and needs
no code changes to the detection engine.

## Permissions strings

WireBrake v1 requests no camera, microphone, contacts, or location
access, so `Info.plist` needs no usage-description strings. If a future
feature adds one (e.g. speakerphone listening), the matching
`NSMicrophoneUsageDescription` must be added with plain-English wording
before release.
