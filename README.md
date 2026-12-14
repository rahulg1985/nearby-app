# Nearby (working name) — social discovery app V2 UI

Meet people physically near you who share something meaningful — profession,
company, college, hobbies, sports, languages, hometown. GPS wide net +
Bluetooth close net, rarity-weighted on-device match scoring, wave → mutual
wave → chat, Event Mode. Requirements: v1.1 doc in
`~/workspace/goals/nearby-match-social-app/files/`.

**Status: V2 UI upgrade built (2026-12-14), demo mode default.**
V2 (per `docs/UI_COMPETITOR_AUDIT.md`): match celebration (convergence
spring, ring burst, hand-rolled violet confetti, success haptics), profile
photos (pick + square crop, stored on-device as base64 in demo mode;
gradient-initial placeholders, no stock photos), one profile prompt +
on-device icebreaker openers + match-context chat header, radar life
(arrival springs, BLE pulse rings, sweep-ping highlights, breathing
centre), motion basics (wave particle burst, breathing visibility pill
with countdown ring, staggered card entrances, shimmer skeleton, haptics
pass). Reduce Motion softens all of it, never gates function. New free
deps: `image_picker`, `image`. iOS photo/camera usage strings added. iOS first; Android architecture
ready (same Flutter codebase, platform permissions already declared).
Zero-cost launch shape: Firebase free tier, no Redis, throttled presence
writes, on-device scoring, no map SDK (§13 of the doc).

## Run it (demo mode — no config needed)

```
flutter pub get
flutter run            # iPhone or simulator
```

Demo mode: sign-in is simulated, 10 seeded nearby people (3 "in this room"
via simulated BLE), 2 incoming waves, seeded people wave back after a few
seconds, chat replies are simulated, event join code is **123456**.
Nothing leaves the phone.

Try: sign in → age gate → profile/tags → Go visible (1 hour) → radar →
tap a person → Wave → match moment → chat. Waves tab: wave back at Priya
or Marcus for an instant match. Events tab: join with 123456.

## Architecture

```
lib/
  core/       models (band-only distance, never coordinates), rarity-weighted
              match scoring, presence throttling + geohash, moderation
              wordlist, design tokens/theme (dark mode day one)
  services/   backend.dart (interface) · demo_backend.dart (seeded, offline)
              firebase_backend.dart (Auth/Firestore/FCM, geohash presence
              + TTL) · sensors.dart (LocationService/BleService interfaces;
              geolocator + flutter_blue_plus scan + flutter_ble_peripheral
              advertise; demo simulators) · app_config.dart
  state/      AppState controller — all backend/sensor access via interfaces
  features/   onboarding (<60 s), discovery (radar/list, visibility pill),
              profile card + match moment, waves inbox + chat,
              events, settings/privacy/safety
  widgets/    ScoreRing, TagChip, BandPill, WaveButton, VisibilityPill, Avatar
```

Privacy invariants: visibility off by default and time-boxed; presence is a
~100 m-snapped geohash point with expiry, never raw GPS or history; distance
shown as bands only; BLE IDs rotate every ~12 min; chat only after mutual
wave; block/report/delete in-app (Guideline 1.2).

## Going live on Firebase (needs Rahul's Google account, ~15 min)

1. console.firebase.google.com → create project (e.g. `nearby-app`), free
   Spark plan, no credit card.
2. Add iOS app with bundle ID `com.rahul.nearby`; download
   `GoogleService-Info.plist` → put in `ios/Runner/` (add to Runner target
   in Xcode). Add Android app `com.rahul.nearby` later →
   `android/app/google-services.json`.
3. Enable Authentication → Sign in with Apple + Google. (Apple provider
   needs the Sign in with Apple capability on the App ID in the Apple
   Developer portal.)
4. Create Firestore database; paste rules from `docs/FIRESTORE_RULES.md`;
   enable TTL on `presence.expiresAt`, `bleIds.expiresAt`, `waves.expiresAt`.
5. Build with config, either:
   - native files above + `--dart-define=FIREBASE_NATIVE_CONFIG=true`, or
   - `--dart-define=FIREBASE_API_KEY=… --dart-define=FIREBASE_APP_ID=…`
     `--dart-define=FIREBASE_PROJECT_ID=… --dart-define=FIREBASE_SENDER_ID=…`
   In Codemagic, add these as env vars in the workflow.
6. Push: upload APNs auth key in Firebase → Project settings → Cloud
   Messaging (needs Apple Developer portal key).

Until then the app stays in demo mode automatically.

## Ship checklist (TestFlight)

Rahul approved using the team signing key in Codemagic for this app
(2026-12-11). Remaining steps needing the live browser:

1. Create GitHub repo `rahulg1985/nearby-app` and push this code
   (deploy-key route needs the key added in repo settings).
2. Codemagic: add app from the repo; create env group
   `app_store_credentials` with `CERTIFICATE_PRIVATE_KEY` (per-app group —
   does not carry over from other apps); confirm App Store Connect
   integration named `codemagic`.
3. App Store Connect: create app record, bundle ID `com.rahul.nearby`,
   name = final app name (open decision), SKU e.g. `nearby001`.
4. Apple Developer portal: register App ID `com.rahul.nearby` with
   Sign in with Apple + Push Notifications capabilities (fetch-signing-files
   with `--create` handles provisioning; capabilities may need a manual pass).
5. Build branch `main` in Codemagic → TestFlight internal testing.
6. Fill Beta App test info (avoids the "post-processing failed" external
   beta-review noise his other apps hit).

Already done in repo: unique icon (md5-verified vs his other apps),
`ITSAppUsesNonExemptEncryption=false`, all four orientations in both
Info.plist keys, location/Bluetooth usage strings, Android permissions,
`codemagic.yaml`.

## Renaming the app (final name is an open decision)

1. `lib/services/app_config.dart` → `appName` (+ `bundleId` if changing).
2. `ios/Runner/Info.plist` → `CFBundleDisplayName`.
3. Bundle ID: `ios/Runner.xcodeproj` PRODUCT_BUNDLE_IDENTIFIER,
   `android/app/build.gradle.kts` applicationId/namespace,
   `codemagic.yaml` BUNDLE_ID. Note: changing bundle ID after ASC app
   creation means a new ASC app record — decide before step 3 above if
   possible.

## Tests

```
flutter analyze        # clean
flutter test --concurrency=1
```

Unit: match scoring (rarity, modes, explanation tags), presence throttling
(cost lever), geohash + neighbours. Widget: onboarding, invisible-first
discovery → radar, wave-back match. Golden: components (dark).
