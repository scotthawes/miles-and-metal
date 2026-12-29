# The run notification gets the lap action

Spec: `docs/plans/running/spec.md` ("During. … Lap button, pause/resume, stop
with hold-to-confirm. Notification mirrors these.").

## Why

The live run screen has a lap button, pause/resume and stop. The ongoing
notification mirrors pause/resume and stop, but not lap: a runner with the phone
in a pocket cannot mark a lap without unlocking it. The pieces exist — the
controller has `lap()`, the screen has a handler for notification actions, and
the Kotlin service already adds and routes two actions.

## What changes

- **`lib/runs/run_service.dart`** — `start` gains a `lap` label and sends it
  with the other three.
- **`lib/runs/ui/run_screen.dart`** — sends `t.runLap` while the recorder is
  running and an empty label otherwise, on both `start` and every `update`, so
  the notification never shows a lap button the screen would not accept. The
  action handler calls the controller like its siblings.
- **`lib/runs/run_controller.dart`** — `lap()` gives a selection haptic, so the
  tap from a pocket is confirmed without unlocking the phone.
- **`android/.../RunService.kt`** — a `RUN_LAP` action, a `lap` action button
  shown between pause/resume and stop while the run is not paused, and a
  `"lap"` method call back to Dart.

## Decisions

- **The label follows the recorder, not the paused bit.** A run can be
  `waitingForFix` (not paused, no lap yet); gating the button on `paused` alone
  showed a lap action there while the screen hid its controls. The label is
  empty unless the state is `running`, so one rule decides and the Kotlin side
  only renders a non-empty label.
- **The handler does not re-check the state.** `RunRecorder.lap()` already
  returns unless the run is running, and an unconditional branch matches
  `pause`, `resume` and `stop`.
- **A lap is confirmed by a haptic.** The notification text is distance and
  time; a lap does not change it, so the runner needs a signal that the tap
  registered.
- **The label is the existing `t.runLap`.** No new copy; the notification's other
  labels are the same uppercase keys (`t.runPause`, `t.runResume`,
  `t.runStopHold`).
- **Three actions is the safe maximum.** Pause/resume, lap, stop; Android is not
  asked to collapse a fourth.

## Tests

- `test/run_service_test.dart`: `start` carries the lap label; `update` carries
  the current label (empty when the run cannot lap); a `lap` action arriving
  from the platform reaches `RunService.onAction` like the others.
- `test/run_recorder_test.dart`: a lap before the run is running records
  nothing, which is the rule the notification now mirrors.
- The ticket's open item and the spec's Tracking UI row are updated: the
  notification now covers pause, lap and stop.
- The Kotlin change is covered by review, not a widget test: it adds a button
  and one `when` branch, and the channel contract is tested on the Dart side.
- Full `flutter test` and `flutter analyze`.
