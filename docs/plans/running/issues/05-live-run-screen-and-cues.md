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
