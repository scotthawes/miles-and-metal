# 06 — Interval builder and execution

**Blocked by:** 05
**Size:** M

## Outcome

Build "4 × 4 min hard / 2 min easy with warm-up and cool-down" once, save it,
and have the app run the session and talk you through it.

## Scope

- `IntervalTemplate`: name, sport, steps of `warmup | work | recover | repeat |
  cooldown`, each with duration or distance and an optional target band.
- Builder screen: add/reorder/delete steps, repeat groups, duplicate template,
  delete, start.
- Execution inside the run: current step, time/distance remaining, audible
  countdown for the last 3 s, transition announcement, auto-advance.
- Interval snapshot saved on the run so the detail screen can show planned vs
  actual per step.
- Templates included in backup.

## Out of scope

Importing structured workouts, syncing templates, coach-authored plans.

## Acceptance

- A `3 × (5 min work / 1 min recover)` template executes with correct
  transitions and announces each one.
- Pausing the run pauses the interval clock.
- The saved run shows per-step planned vs actual duration.
- Templates survive backup/restore.
- Starting a template with GPS still waiting does not skip the warm-up.

## Tests

Unit: step expansion, repeat groups, transitions, pause interaction. Widget:
builder validation (empty template, zero-duration step).

## Touch points

`lib/runs/intervals/`, `lib/runs/ui/interval_builder.dart`,
`l10n/*.arb`.
