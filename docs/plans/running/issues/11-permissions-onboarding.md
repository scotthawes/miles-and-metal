# 11 — Permissions, onboarding and first-run flow

**Blocked by:** 02, 03
**Size:** S–M

## Outcome

A new user can go from install to a recorded run without hitting a dead end or
being asked for something unexplained.

## Scope

- Just-in-time prompts, never at launch: location when starting the first run,
  background location explained before the system dialog, BLE when opening the
  strap screen, HC when enabling write-back or sleep.
- A "Running" section in Settings: units, max HR, resting HR, auto-pause default,
  cue verbosity, strap, export format, delete all runs.
- Explainer screens for the two non-obvious permissions (background location,
  BLE) with a "why" line and a path to fix a denial in system settings.
- Degraded paths: denied background location → warn that locking the screen may
  stop the run; denied BLE → runs still record; no HC → manual HR only.
- About screen keeps the upstream GPLv3 + §7(b) attribution and adds the fork line.

## Status (2026-11-10)

The denied-location dead end is fixed: the run shows a card and a settings
shortcut instead of waiting for ever (`docs/plans/running/permission-paths.md`).
Nothing prompts at launch; location, strap and Health Connect ask where they are
used. No background-location permission is requested: the foreground service
keeps recording with the screen locked. The strap screen now explains a Bluetooth refusal (`docs/plans/running/ble-permission.md`):
a denied permission links to the app's settings page and Bluetooth off links to
the system switch. A background-location explainer is moot: the app does not request that
permission. Still open: the Running settings section (it would duplicate General
and Training), a strap-denial hint on the live run screen, and the About fork
notice, which needs the owner's §7(b) wording because the repository has no
LICENSE/NOTICE file.

## Out of scope

Account, cloud backup, watch pairing.

## Acceptance

- Fresh install → start a run → grant location → record → stop → save, with no
  prompt before the first run.
- Denying background location shows a persistent in-run warning, not a crash.
- Denying BLE leaves the app fully usable.
- Every setting survives backup/restore.
- About shows both the upstream attribution and the fork notice.

## Tests

Widget: permission states rendered from fakes; settings persistence. Manual:
one clean-device install pass.

## Touch points

`AndroidManifest.xml`, `lib/runs/ui/onboarding.dart`, settings screen,
`lib/screens/about_screen.dart`, `l10n/*.arb`.
