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
  `interval` field, so the format does not change and the detail screen can
  render both.
- **The builder writes through `fit.saveIntervalTemplate`**, the same settings
  path as circuits and routines; no new file, no new backup code.

## Tests

- `test/run_interval_model_test.dart` — expansion, JSON, validation.
- `test/run_interval_runner_test.dart` — transitions, countdown, pause, distance
  steps, snapshot, empty plan.
- `test/interval_templates_test.dart` — save, replace, delete, reset, blob.
- `test/interval_builder_test.dart` — an empty list, a saved template, an
  unnamed template refused, delete.
- `test/run_session_interval_test.dart` — the snapshot on `RunSession` and
  through its JSON.
- `test/run_detail_test.dart` — planned versus actual rows.
- Full `flutter test`, `flutter analyze`, `test/i18n_test.dart`.

## Follow-ups

- Richer transition lines (step number, target zone) than the current kind name.
- The live card could show the step number and the next step's duration.
- Device pass: a real interval session with the screen locked, and a paused run
  crossing a step boundary.
