# Adaptive GPS sampling interval

Spec: `docs/plans/running/spec.md` — "GPS | adaptive: 1 Hz moving (>0.5 m/s),
5 s stationary" · ticket
`docs/plans/running/issues/02-gps-recorder-service.md`.

## Why

The location bridge asks both providers for a fix every second for the whole
run. The spec already asks for the adaptive rule; the recorder already knows the
reported speed on every fix. A stationary runner should not pay the battery of a
1 Hz request.

## What changes

- **`lib/runs/recorder/adaptive_interval.dart`** — the spec's rule as a pure
  function: 1 s above 0.5 m/s or while the speed is unknown, 5 s at or below.
- **`lib/runs/recorder/location_source.dart`** — `setInterval` on the source
  contract; the manual and test sources implement it as a no-op.
- **`lib/runs/recorder/android_location.dart`** — forwards the interval with the
  same exception handling as `start` and `stop`.
- **`android/.../LocationBridge.kt`** — keeps the current interval (clamped to
  1–10 s), re-requests the active providers through one `register` helper when
  it changes, and reports whether the change was applied.
- **`lib/runs/recorder/run_recorder.dart`** — sends the fast interval on start,
  re-reads stillness on every fix, and syncs on every state change (manual
  pause/resume, auto-pause and auto-resume).

## Decisions

- **Two bands, exactly as the spec says.** An earlier draft added a 2 s walking
  band; the spec's line is the standard, so a jog at 1.5 m/s samples at 1 Hz.
- **Stillness needs two slow fixes.** A single fix at the threshold is noise;
  entering the 5 s band after two consecutive fixes at or below 0.5 m/s keeps a
  noisy speed from re-registering the request every second. One moving fix
  returns to 1 s immediately.
- **Auto-pause keeps its timing.** While auto-pause is armed and the run is not
  paused, the recorder stays at 1 s: slowing to 5 s before the 5 s hold has
  elapsed would push the pause detection to about 7 s and starve the resume
  window. Once paused, the 5 s band applies.
- **A paused or restored-paused run samples at 5 s.** Resume is user-driven or
  waits one sample; the battery saving is the point of the stationary band.
- **No distance filter.** Ticket 02 asked for 3 m; a distance filter suppresses
  the stationary fixes auto-pause and resume need, and `minTime` already
  throttles. The ticket now records the decision.
- **Requests only on a change.** The recorder compares the wanted interval with
  the last one, but forces the fast interval unconditionally on start so a
  previous run left at 5 s cannot slow a new one.

## Tests

- `test/run_adaptive_interval_test.dart`: above, at and below the threshold, a
  negative speed, and an unknown speed.
- `test/run_recorder_test.dart`: a start sends 1 s; one slow fix is not
  stillness; two slow fixes send 5 s; the next moving fix sends 1 s.
- `test/run_location_test.dart`: the interval reaches the platform channel with
  its milliseconds.
- Full `flutter test` and `flutter analyze`; the Kotlin change is verified by
  review and the device pass.
