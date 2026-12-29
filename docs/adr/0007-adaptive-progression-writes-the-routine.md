# ADR 0007 — Adaptive progression writes the routine target

Status: proposed 2026-11-10
Context: the owner asked for exercises that progress over time; the app has
`autoProgress` (weight or reps), per-exercise ladders and level-up hints, but a
programme is static once imported.

## Decision

- **Double progression for strength.** A routine exercise's target is its reps
  at a load. Every working set at the target reps advances one rep, up to the
  rep ceiling (target + 2); at the ceiling the load adds one progression step
  and the reps return to the base.
- **Stalls are derived, then deload.** Two consecutive saved sessions for the
  same routine and exercise that miss the target hold it; a third reduces the
  load by a tenth, rounded to the step.
- **The routine is the target store.** After a saved session started from a
  routine, the exercise's planned reps/load in that routine are updated. There
  is no separate programme state. The update is forward-only: deleting the
  session does not roll it back.
- **Running progresses by weekly distance blocks.** Four weeks: three building
  weeks at +10%, then a down week at 70% of the block's start. A week under
  target holds the next target. The first target is asked once.
- **One switch.** Adaptive progression replaces `autoProgress` when on, with a
  per-exercise opt-out.
- **Level ladders stay.** A variant swap still happens through the existing
  hint; the new exercise starts its own target.

## Why

- One rule the user can predict, and one place the target lives, so a routine
  opened at the gym already shows today's load.
- Deriving stalls from history avoids a counter to store, sync and corrupt;
  stored counters also lie after a delete or an edit.
- Weekly distance is the running analogue of load: it is what the app already
  totals and what runners track.
- Replacing `autoProgress` avoids two engines disagreeing about the next load.

## Consequences

- A routine target is mutable state; copying a routine copies its phase.
- Deleting a session after it advanced a target leaves the routine ahead.
- A missed running week holds the block, so blocks can run longer than four
  weeks.
- Quality sessions keep their structure; only weekly easy volume follows the
  block.
- The pack's routines become starting points: their prescribed reps are the
  base the engine builds from.

## Alternatives considered

- **A fixed multi-week programme**: predictable but the app cannot adapt to a
  good or bad week.
- **Derive the target at session start from history**: no routine writes, but
  the routine card no longer shows today's load and every screen must agree on
  the derivation.
- **A stored miss counter**: simple, but wrong after edits and deletes.
- **Autoregulation by RPE**: needs reliable RPE entry and a different rule set.
