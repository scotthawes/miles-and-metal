# Permission paths: a denied location is a visible dead end

Ticket: `docs/plans/running/issues/11-permissions-onboarding.md`.

## Why

The ticket asks that "denying … shows a persistent warning, not a crash". Most
of the flow already holds: nothing is requested at launch, location is asked for
when the first run starts, the strap asks when its screen opens, and Health
Connect asks when a metric is enabled. The one real dead end is a denied
location: `AndroidLocation.start` ignored the platform's `false`, so the run sat
on "Waiting for GPS…" for ever with no explanation and no way out.

## What changes

- **`lib/runs/recorder/location_source.dart`** — `denied`, default false.
- **`lib/runs/recorder/android_location.dart`** — remembers a `false` from the
  platform `start` call.
- **`lib/runs/ui/run_screen.dart`** — while the recorder waits for a fix, polls
  the source every two seconds for up to thirty; when it reports denied the
  waiting text becomes a card that says location is off and offers a shortcut to
  the app's settings page. Returning from settings resumes the source and the
  poll, so a permission granted there starts the run without restarting it.
- **All 17 ARBs** — `runLocationOff`.

## Decisions

- **Poll, not a one-shot timeout.** The platform call is fire-and-forget inside
  the recorder, and the first-run permission dialog routinely outlives a single
  three-second check; a two-second poll over thirty seconds covers the dialog,
  a slow fix and a settings round trip.
- **The shortcut opens the app's settings page.** The bridge returns false for a
  denied permission and for location being off, and the app cannot tell them
  apart; the app page is the one place that leads to both fixes.
- **No background-location permission is requested.** The run is a foreground
  service of type location, which keeps recording with the screen locked; the
  ticket's "denied background location" warning has no trigger here. Recorded in
  the ticket status rather than inventing a prompt for a permission the app does
  not use.
- **The Running settings section is not duplicated.** Units, HR, strap, cues and
  auto-pause already live under General and Training; a second section would be
  two sources of truth. The ticket's "export format" has no meaning while only
  GPX exists.
- **The About fork notice waits for the owner.** The repository carries no
  LICENSE/NOTICE file and the §7(b) wording is a legal statement, not copy to
  invent; the ticket records it as needing the owner's text.

## Tests

- `test/run_location_test.dart`: a false from the platform marks the source; a
  granted start leaves it clear.
- Full `flutter test` and `flutter analyze`; the banner itself needs the device
  pass (deny location once and start a run).
