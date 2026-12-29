# ADR 0001 — Two stores, one seam

Status: accepted 2026-11-06
Context: the running feature (`docs/plans/running/spec.md`) and the gym store
it is built beside.

## Decision

Runs keep their own store (`documents/runs/<id>.json` + `index.json`) and
`LoggedSession` keeps its shape and its home in the `gymmane_v1` blob. The app
reads both through one module, `TrainingLog` in `lib/log/`, which answers
day-and-month questions about **activity entries** and classifies each entry as
strength or cardio.

The seam is read-only. `FitState` and `RunStore` keep their write paths;
`TrainingLog` hydrates run summaries at startup, is refreshed when the run store
changes, and degrades to gym-only if the run index cannot be read.

## Why

Adding running without a seam produced two training logs: two day rules, two
heart-rate readers, two backup lifecycles, and twenty screens that knew only
about `fit.sessions`. A run could not appear in History or a day without a
bespoke widget and a `FutureBuilder`, and folding a run into the gym log as a
session would have added sets, tonnage, muscle heat and a distance “PR” that the
user never lifted.

Two stores behind one interface keeps spec invariant 3 (“the gym store is
untouched; runs do not go into the `gymmane_v1` blob”) while giving callers one
thing to learn. Classification at the seam is what makes “runs count as
sessions and distance, never as sets or tonnage” a rule with a single home.

## Consequences

- New UI reads `TrainingLog`, not `RunStore` or `fit.sessions`, when the
  question is about activity. Screens that need a gym session's exercises still
  take the `LoggedSession` out of a strength entry.
- `TrainingLog` holds run **summaries** only; a run's route and samples stay on
  disk until its detail screen loads them.
- Aggregates that still read `fit.sessions` (heatmap, streak, Progress totals)
  remain gym-only until they are moved onto the seam; that is deliberate, not an
  oversight.
- The one-way `outdoor-run`/`outdoor-cycling` migration stays. Reversing it is a
  separate decision about the model, not a side effect of this seam.

## Alternatives considered

- **Fold runs into `LoggedSession`** (one entity, one store). Would make two
  streams impossible by construction, but reopens invariant 3 and the model
  decisions, rewrites run persistence, and puts the gym schema on a migration
  path. Left open as a deliberate future decision rather than taken here.
- **Leave runs as they are, keep adding per-screen integrations.** Rejected:
  every new surface would pay the same async-and-two-stores tax, which is how
  the second log appeared in the first place.
