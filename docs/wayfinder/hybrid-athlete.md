---
label: wayfinder:map
state: closed
created: 2026-11-07
---

# Hybrid athlete: one activity model behind every summary

## Destination

An architecture spec and staged migration plan for one activity model — strength
and cardio as peers — behind every summary surface, with the fork's
upstreamability intact. Reaching the end means a spec and a plan another session
can execute: nothing left to decide.

Spec: [Hybrid athlete: one activity model behind every summary](../plans/hybrid-athlete/spec.md)
(`ready-for-agent`). The tickets below settle the decisions it defers.

Reached 2026-11-07: all nine tickets are closed and the spec is the destination
— nothing left to decide. Implementation is a separate effort, starting at the
staged migration in the spec.

## Notes

- **Planning only.** Tickets resolve decisions. Implementation is a separate
  effort once the route is clear; no ticket in this map lands production code.
- Tracker is local markdown (GitHub issues are disabled on the fork):
  this file is the map, tickets live in `tickets/`, blocking is `blocked_by`
  in front-matter, a claim is `assignee` in front-matter.
- Refer to tickets by name, never by number.
- Frontier query: a ticket is takeable when its front-matter has `state: open`,
  no `assignee`, and every `blocked_by` ticket is `state: closed`.
- Every session reads `GLOSSARY.md` (TrainingLog, activity entry, strength
  entry, cardio entry) and `docs/adr/0001-two-stores-one-seam.md`. The seam
  exists; this map decides whether it stays or becomes a real domain model.
  Metric work also reads ADR 0003; implementation reads ADR 0004 for the
  shared-file boundary.
- Skills to consult when resolving: `grilling`, `domain-modeling`,
  `codebase-design`; `prototype` for the two prototype tickets.
- The fork is `InlitX/GymMane`; spec invariant 4 keeps new work in its own
  folders with minimal edits to shared files.

## Decisions so far

- **Domain shape** — one `Activity` with a kind (strength | cardio) and a
  payload; `LoggedSession` becomes the strength payload, `RunSession` the
  cardio one. Settled 2026-11-07.
- **Persistence** — one repository interface over two storage adapters:
  strength in the preferences blob, cardio in files. Spec invariant 3 holds;
  the domain sees one store. Settled 2026-11-07.
- **Shared metrics** — duration, activity count, trained days and average/max
  heart-rate fields; volume and sets are strength's, distance is cardio's, and
  absence is never rendered as zero. No cross-kind load metric and no
  time-in-zone aggregate. Settled 2026-11-07.
- **Migration** — no data migration: the model is a read-time projection, and a
  guarded activation takes a backup, validates the run index and records a
  marker. Both stores stay writable and unchanged, so rollback is installing the
  previous build. Settled 2026-11-07.
- **Summary composition** — one summary component parameterised by kind, with
  per-kind detail adapters. Settled 2026-11-07.
- **First surfaces** — Home's Today and week stats, then History, then
  Progress, then Profile/share/export. Settled 2026-11-07.
- [Activity model: identity, kind and payload contract](tickets/01-activity-model-contract.md):
  identity is derived `kind:startMs` (ADR 0002), so no store schema changes;
  shared fields are start, duration, name, note and HR scalars; payload keeps
  kind-only detail; all-cardio is cardio, mixed and empty are strength.

- [Repository interface and storage adapters](tickets/02-repository-and-storage-adapters.md):
  day/month/week/range reads plus `save`/`delete` and lifecycle methods; gym
  sessions live, run summaries cached; the repository owns every write and
  notifies once after persisting; a same-kind same-start save is rejected.

- [Shared metrics contract for summaries](tickets/04-shared-metrics-contract.md):
  a closed metric vocabulary with a scope, canonical unit and aggregation rule;
  per-kind adapters supply readings and one fold totals them; absent is not
  zero; a series names one metric; heart-rate time is not a metric; an
  all-cardio session contributes distance from set `km`.

- [Progress charts without mixed units](tickets/07-progress-charts-without-mixed-units.md):
  one All / Strength / Cardio filter; the hero metric follows the filter;
  time-by-kind is the only stacked series; the heatmap stays kind-neutral;
  strength cards hide in Cardio; cardio gains distance, pace and average-HR
  trends; no run PRs and no load number in this effort.

- [Upstream boundary and the shared-file edit budget](tickets/09-upstream-boundary.md):
  hybrid logic in `lib/log/`; shared files import, wire, route or delegate one
  expression; `models/workout.dart` and the on-disk formats frozen; Progress
  replaced after a mechanical card extraction; the shared-file diff is reported
  and reviewed, with no line cap.

- [Migration and rollback into the unified model](tickets/03-migration-and-rollback.md):
  there is no data migration — Activities are derived on read; the one-shot step
  is an activation that backs up, validates the run index and records a marker;
  cardio inside sessions is classified, not extracted; rollback is the previous
  build.

- [Lifecycle: backup, restore, reset and auto-backup](tickets/08-lifecycle-unification.md):
  a new activity of either kind triggers a backup; the digest covers both; a
  run-aware zip restores as a snapshot while an old zip keeps runs; reset and
  clear-workouts clear both kinds and their markers; the recording checkpoint
  survives a restore.

- [Summary component API and kind adapters](tickets/05-summary-component-api.md):
  prototype verdict is variant B, a stat-grid card with a fixed three-slot
  strip; one layout serves both kinds with per-kind slots and absent slots
  collapse.

- [Home and Today for a hybrid athlete](tickets/06-home-today-layout.md):
  Today-first hero; the remaining kind becomes the primary start after one is
  done; a rest day offers two equal optional starts; the week card keeps separate
  tiles and a time-by-kind stack.

## Not yet specified

<!-- fog: in scope, not sharp enough to ticket -->

- A cross-kind **load** metric (TRIMP, sRPE) — deliberately deferred by the
  shared-metric decision; revisit once duration and HR coverage are real.
- **Export and Health Connect per kind** — today runs never reach HC and only
  strength exports to FIT; what a hybrid export writes is not sharp yet.
- **Intervals across kinds** — ticket 06 of the running feature is built on
  cardio only; whether intervals become an Activity-level concept is unclear.
- **Sleep, readiness and recovery** — the app records sleep beside strength;
  a hybrid model may want it at the activity level.
- **Multi-sport activities** (a brick session) — undecided whether one Activity
  can carry several kinds or must be several Activities.
- **Run bests as PRs** — longest distance and best average pace could join the
  PR card; fastest efforts need splits and a run-PR model, so this effort keeps
  PRs exercise-based.

## Out of scope

- Live map, tiles, segments, matched activities, social anything — ruled out by
  the running spec's non-goals and not part of a summary architecture.
- Watch recording and always-on screen.
- Rewriting the upstream-shared screens wholesale: upstreamability is a
  constraint on this map, so the plan works through adapters, with Progress as
  the single routed replacement after its cards are extracted.
- Implementation. This map produces decisions, not code.
