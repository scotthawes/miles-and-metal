# Rebrand to Miles & Metal

Status: implemented 2026-12-28 (ticket #35).

## Scope

- User-facing name changed to **Miles & Metal** across the 17 locale files,
  app title, Android label, About hero, onboarding, home widgets, share cards,
  wear title, notifications and exported PDF/GPX/share files.
- Source-code and legal-terms links point at the new own repo
  (`scotthawes/miles-and-metal`).
- Required GPLv3 §7(b) attribution remains unchanged: **Based on GymMane by
  InlitX**.
- Internal compatibility identifiers stay unchanged for existing phone data:
  `com.gymmane.app`, `gymmane_v1`, backup entry `gymmane.json`, method channels
  and notification resource names.
- README rewritten for the new own-repo identity; repo/issue-tracker docs point
  at the renamed repo.
- Tests updated for the new visible name and PDF/GPX metadata.

## Deferred

- New icon / store screenshots and Fastlane metadata refresh.
- Changing application ID to a new brand ID (requires fresh app install).
- Changing the Dart package name from `gymmane`.

## Verification

- `flutter analyze --no-pub` — clean.
- Targeted branding/About/export tests — green.
- Full `flutter test --no-pub --timeout 60s` suite — 1488 passed, 3 skipped.
