# Adaptive progression: strength targets and running blocks

ADR: `docs/adr/0007-adaptive-progression-writes-the-routine.md` · glossary:
`GLOSSARY.md` (target, rep ceiling, progression step, stall, deload, running
block, weekly running target).

## Why

The imported pack is a set of fixed sessions. The owner asked for exercises
that progress over time, for both S&C and running, with the app deciding from
what was actually done.

## What changes

- **`lib/progression/adaptive.dart`** — the pure rules: the next target from a
  saved session and the routine's target, and the running block target for a
  week. No widgets, no state.
- **`lib/state/progression_state.dart`** (a `fit_state` part) — the switch, the
  per-exercise opt-out, the per-exercise phase, and the running target/block
  state; persisted in the settings blob.
- **Strength wiring** — after `fileSession` persists a session started from a
  routine, apply the rule to that routine and write the planned sets/load. The
  session screen shows the target in the exercise header before the first set.
- **Running wiring** — Home gains a weekly running card and Progress a row:
  target, progress, block week, next week's target. The first target is asked
  once; a week is evaluated when the calendar week changes.
- **Settings** — an "Adaptive progression" row with the per-exercise opt-out
  list; the old `autoProgress` row is hidden while adaptive is on.
- **The pack** stays as content: its reps are the bases the engine builds from.

## Decisions

- **Strength: reps first, then load.** Every working set at the target advances
  one rep to a ceiling of +2; then one progression step and back to the base.
- **A saved session records the target it was judged against.** The routine only
  holds today's target, so the stall streak reads the prescription carried by
  each session rather than guessing what the target used to be.
- **Stalls from history.** Two consecutive saved sessions for the routine and
  exercise that miss the target hold it; a third deloads a tenth.
- **Forward-only targets.** A saved session advances the routine; a delete does
  not rewind it.
- **Running: four-week distance blocks.** Three weeks at +10% of the block's
  start, then 70% for the down week; a short week holds the next target.
- **The block reads 100%, 110% and 120% of the start, then 70%** — the target
  asked once is week one, and the next block starts where this one peaked.
- **Quality sessions do not change**; only the weekly distance target moves.
- **Adaptive replaces `autoProgress`** when on, with a per-exercise opt-out.

## Tests

- Pure rule tests: advance a rep, reach the ceiling, add the step, miss twice
  (hold), miss three times (deload), a bodyweight exercise (no load step).
- Running block tests: four weeks, the down week, a short week holding, the
  first target.
- Integration: a saved routine session updates the routine; the opt-out leaves
  it alone; a session with no routine changes nothing.
- Widget: the session shows the target; Home and Progress show the running
  target.

## Sequencing

1. Import diagnostics and a current build (done in this session).
2. Strength engine (built 2026-11-11, `lib/progression/adaptive.dart`) and wiring
   (built 2026-11-11: the prescription rides with the session, the routine's
   plan is rewritten after a save, the switch and opt-out are in settings).
3. Running blocks and surfaces.
4. Device pass: a real lift through a phase and a real running week.
