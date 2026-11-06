# 05 — Live run screen, splits and audio cues

**Blocked by:** 02, 04 (03 improves it but is not required)
**Size:** L

## Outcome

The screen you actually use while running, plus the voice that tells you how
it is going without you looking.

## Scope

- Start sheet: sport (run/ride), type, target band shown, template picker,
  treadmill/manual mode, "waiting for GPS" state.
- Live screen: elapsed, moving time, distance, current and average pace
  (speed for ride), HR and zone, current split, lap button, pause/resume, stop
  with hold-to-confirm. Screen may lock; state stays correct.
- Splits panel: current split, previous splits, manual laps marked.
- `CueEngine` on `VoiceCoach`:
  - split → split time, average pace, HR, zone;
  - state → start, pause, auto-pause, resume, stop;
  - band breach → pace or zone alert after 20 s outside, 60 s cooldown;
  - respects the app's existing voice on/off and language, and a per-run mute.
- Notification actions wired to the same recorder.

## Out of scope

Intervals (06), map, always-on screen, watch.

## Acceptance

- With a fake 1 Hz source, a 5 km run produces 5 splits with correct times.
- Lap button creates a manual lap without disturbing the auto split counter.
- Leaving the band for 21 s speaks one alert; staying out does not repeat until
  the cooldown expires.
- Pausing and resuming does not duplicate or lose a split.
- Kill/restart mid-run restores the live screen from the checkpoint.

## Tests

Widget with fake streams; unit for cue rules and debounce; golden only for the
split row, not the whole screen.

## Touch points

`lib/runs/ui/`, `lib/runs/cues/cue_engine.dart`, `lib/services/voice_coach.dart`
(no signature change), `lib/app/app_shell.dart` (entry point).

## Built

- **A GPS source at last.** Ticket 02 shipped `LocationSource` with no
  implementation. `LocationBridge.kt` + `AndroidLocation` now supply it:
  LocationManager, GPS and network, 1 Hz, accuracy and speed passed through,
  permission requested at run start. The manifest's fine-location permission
  is no longer capped at API 30.
- **`run_screen.dart`** — elapsed, moving time, distance, current and average
  pace (speed in km/h for rides), HR with zone, splits and the live partial,
  manual laps listed under the splits, lap, pause/resume, hold-to-stop. Back
  saves instead of discarding. Pace reads `—` under 50 m rather than an absurd
  number. A strap that drops shows `Reconnecting…` in the HR row instead of
  freezing on the last beat, and speaks when it recovers.
- **`run_start_sheet.dart`** — sport (run/ride) and type, reached from the Start
  sheet, with the selected type's target band shown under the chips, an
  auto-pause switch and a treadmill switch; `RunSetup` carries the choices to
  the screen.
- **Treadmill mode** — no GPS: a manual source ticks the clock, `+0.1` and
  `+1.0 km` buttons move the distance and close splits, and the run saves with
  `source: manual` and no route. Auto-pause is forced off, since a treadmill run
  never moves.
- **`RunController`** — ticks the screen, writes the checkpoint every 5 s, and
  on finish applies the Health Connect heart-rate fallback before saving.
- **`RunRecorder.snapshot/restore`** — a dead app no longer loses the run; the
  first fix after a restore anchors the polyline instead of teleporting it.
- **`CueEngine`** — the debounce rules are built and tested (20 s breach,
  60 s cooldown, split announced once), and `RunCueRunner` now speaks them:
  start, pause, resume, stop, each closed split with its time, and a band
  breach. A split line speaks its time, pace, average HR and zone when the
  strap gave heart rate, and falls back to time alone when it did not. The run
  screen respects the app's voice setting, the run's language and a per-run
  mute.
- **Resume** — the start sheet reads `checkpoint.json`. An interrupted run is
  offered as resume or discard; resume rebuilds the recorder from the snapshot
  (including sport and type) instead of starting a new one.

## Still open on this ticket

- Notification actions cover pause/resume and stop but not lap.
- Whole-screen widget test; only the pure helpers are covered.
- A real run on a phone: permission flow, locked screen, saves and appears in
  history (history itself is ticket 08).


## Review fixes (2026-11-06)

The review of `7579501..HEAD` found three things this ticket claimed but did
not do. All three are fixed and now have tests:

- **Treadmill was only manual on the resume path.** The fresh-recorder branch in
  `run_screen.dart` passed neither `source:` nor `autoPause:`, so a first
  treadmill run recorded as GPS — and, because the `+0.1 / +1.0 km` buttons are
  gated on `source == manual`, it had no way to add distance at all. It saved as
  a GPS run with no route. The construction moved onto `RunSetup.recorder(...)`,
  which both paths share, so the switch and the source are decided in one place
  and can be tested without a widget.
- **The auto-pause switch only reached a resumed run.** Same cause: the fresh
  path never passed `autoPause`, so the switch offered on the start sheet did
  nothing on a new run.
- **A resumed run re-announced every split it had already run.** `RunCueRunner`
  started empty while the restored recorder already held its splits, so the
  first update spoke "start" plus all N closed splits at once. The runner now
  takes the state and split count it is resuming from, and speaks nothing until
  something actually changes.

Also fixed here: the ride's "current speed" tile was the average
(`distanceM / movingSec`), not the speed the run is doing now. `RunRecorder`
now exposes `currentSpeedMps` — the speed the platform reported for the last
fix, or, when it reports none, the rate between the last two route points — and
the tile uses it while the average stays its own row.
