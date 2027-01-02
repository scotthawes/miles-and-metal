# Soleus

Offline, ad-free strength, running and hybrid training for Android and iOS.

Soleus is a personal-use fork of [GymMane](https://github.com/InlitX/GymMane)
by InlitX, extended with running and riding, structured programmes, adaptive
progression and a start-to-finish programme workflow.

## What it does

- **Strength training:** body-map muscle picker, set logging, rest timer, supersets,
  warm-up/drop/failure sets, RPE/RIR, routines and progression.
- **Running and riding:** GPS recorder, live pace and splits, intervals and cues,
  BLE heart-rate strap, zones, run detail and GPX/FIT export.
- **Programmes:** choose a gym, running or hybrid plan, tailor setup from history,
  preview phases, start a plan, follow Today and finish it. Adaptive lifting and
  phase-aware run volume adjust future targets from progress.
- **Progress and data:** history, progress photos, body measurements, strength
  curves, heatmaps, nutrition (beta), CSV/ZIP backup and restore.
- **Private by design:** no accounts, no ads, no analytics and no `INTERNET`
  permission.

## Build

Requirements: Dart SDK `^3.14.0` or later (the `environment` constraint in
`pubspec.yaml`; CI pins Flutter 3.50.4) and the Android SDK.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The release APK is written to `build/app/outputs/flutter-apk/`.

## Data and compatibility

The rebuilt app keeps the existing application ID (`com.gymmane.app`) and local
storage keys so existing phone data survives an update. Internal package and
identifier names are intentionally retained until a full app-ID migration.

## Licence and attribution

Soleus is licensed under the **GNU GPL v3** — see [LICENSE](LICENSE).

In accordance with GPLv3 section 7(b), works based on GymMane must retain the
attribution:

> Based on GymMane by InlitX

See [ADDITIONAL_TERMS.md](ADDITIONAL_TERMS.md) and [CREDITS.md](CREDITS.md) for
the full attribution, third-party art and font credits.
