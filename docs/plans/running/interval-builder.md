# Interval templates, builder and execution

Ticket: `docs/plans/running/issues/06-interval-builder.md` · spec:
`docs/plans/running/spec.md` ("Intervals | in-app builder, saved templates,
executed by the cue engine").

## Why

The app can record a run and cue splits, pace, heart rate and bands, but it
cannot run a structured session. The ticket's example — "4 × 4 min hard / 2 min
easy with warm-up and cool-down" — needs a template built once, executed with
transitions, paused with the run, and saved on the run as planned versus actual.

## What changes

- **`lib/runs/intervals/interval_model.dart`** — `IntervalStep` (kind, seconds or
  metres, optional zone) and `IntervalBlock` (a repeat count over a step list)
  inside `IntervalTemplate`, with JSON.
- **`lib/runs/intervals/interval_runner.dart`** — expands the plan and advances
  on moving time or distance, returns entered steps and the last-three-seconds
  countdowns, freezes while the run is paused (it reads moving time), and keeps
  one record per step with planned and actual values.
- **`lib/runs/intervals/interval_names.dart`** — the kind label from the ARB.
- **`lib/state/interval_state.dart`** — templates in the settings blob, so
  persist, reset and the backup zip carry them with no new store.
- **`lib/runs/ui/interval_builder_screen.dart`** — the list and the editor:
  blocks with a repeat count, steps with a kind, a duration or a distance and an
  optional zone; add, delete, reorder; save.
- **`lib/runs/ui/run_start_sheet.dart`** — pick a saved template before starting,
  and open the builder.
- **`lib/runs/run_controller.dart`** — owns the runner, feeds it on the ticker,
  exposes the current step, and stamps the snapshot on the saved run.
- **`lib/runs/ui/run_screen.dart`** — shows the current step and remaining time
  or distance, and speaks each transition and the countdown.
- **`lib/runs/ui/run_detail_screen.dart`** — per-step planned versus actual.
- **All 17 ARBs** — the interval copy, with `intervalStep` placeholdered.

## Decisions

- **Blocks, not a flat step list.** A repeat group is one block; the model
  expands it in order and the builder edits the block's repeat count instead of
  duplicating steps.
- **Moving time is the clock.** The runner reads the recorder's moving seconds,
  so a paused run freezes the interval without a second pause flag.
- **A resumed run does not start a template.** The checkpoint stores the
  recorder, not the plan; resuming with a fresh template would start the plan at
  the wrong elapsed time. Starting a new run is the only entry for now.
- **The snapshot is planned plus actual per step**, under the run's existing
  `interval` field. A step that was entered carries `reached: true` and its
  actual; a step never reached carries `reached: false` and no actual, so the
  detail shows a dash rather than a fake `0:00`. `seal()` records the step the
  runner stopped in, which is the normal way a run ends.
- **The target zone is announced and shown**, not just stored: entering a step
  with a zone says the kind and the zone, and the live card repeats it.
- **A restored backup carries the templates.** `applyBackup` loads them with the
  rest of the settings, and a test covers the restore path, not only the export.
- **Zero or negative steps are not a valid template**, and a template that fails
  validation shows why (`intervalInvalid`) instead of the field label.
- **Distance steps on a treadmill advance with the manual distance controls.**
  A manual run has no GPS distance by definition; the +0.1/+1.0 km buttons are
  the input, so the step waits for them rather than inventing a distance.
- **The builder writes through `fit.saveIntervalTemplate`**, the same settings
  path as circuits and routines; no new file, no new backup code.
- **The frozen `RunSession` gains only `withInterval`.** The field, the schema
  and the JSON already existed; the copy helper is the one addition.
- **One tick of slack on step 0.** The controller feeds the runner on its 1 s
  tick, so the first step's start is the first tick, not the first fix; the step
  runs up to one second longer. The recorder cannot push interval updates
  without a second listener path, and a second is below the cue resolution.

## Tests

- `test/run_interval_model_test.dart` — expansion, JSON, validation.
- `test/run_interval_runner_test.dart` — transitions, countdown, pause, distance
  steps, snapshot, empty plan.
- `test/interval_templates_test.dart` — save, replace, delete, reset, blob, and
  a restore through `applyBackup`.
- `test/interval_builder_test.dart` — an empty list, a saved template, an
  unnamed template refused, delete.
- `test/run_interval_runner_test.dart` (also) — a stop mid-step keeps the
  elapsed actual and marks the remaining steps unreached.
- `test/run_session_interval_test.dart` — the snapshot on `RunSession` and
  through its JSON.
- `test/run_detail_test.dart` — planned versus actual rows.
- Full `flutter test`, `flutter analyze`, `test/i18n_test.dart`.

## Follow-ups

- Richer transition lines (step number, target zone) than the current kind name.
- The live card could show the step number and the next step's duration.
- Device pass: a real interval session with the screen locked, and a paused run
  crossing a step boundary.
