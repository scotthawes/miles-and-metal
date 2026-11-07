# ADR 0005 — The unified model is a read-time projection, not a data migration

Status: accepted 2026-11-07
Context: the hybrid-athlete spec, ADR 0001 (two stores, one seam), ADR 0002
(derived identity), and wayfinder ticket "Migration and rollback into the
unified model".

## Decision

Activities are derived on read from the two existing stores. There is no data
migration: no session, run or new store is written. The one-shot step is a
guarded **activation** — it takes the existing full zip backup, validates or
rebuilds the run index, and records `hybridModelV1` in the prefs notes.

Both stores remain the only stores and stay writable through the repository. The
formats are frozen. Cardio exercises inside gym sessions are classified, never
extracted; `migrateOutdoorCardioOnce` for `outdoor-run`/`outdoor-cycling` remains
the only data-moving migration.

The activation runs after `loadFromStore()` and after
`migrateOutdoorCardioOnce()`, before first paint. A missing marker means "retry
next launch", never "run the old UI". A corrupt store is skipped, the other kind
still renders, the marker stays unset, and good data is never rewritten.
Rollback is installing the previous build; there is no downgrade migration.

## Why

The formats are frozen (spec invariant 3, ADR 0002). If the data does not move,
a migration has nothing to do that a read cannot do better: the Activity is a
projection, so it is always consistent with the store it reads. A rewrite would
add a destructive step whose only job is to reach the same state, put rollback in
the write path, and double the migration surface — the gym blob *and* the run
files — for no user-visible gain.

Classification already answers the case that would otherwise motivate a move: a
treadmill session is cardio because all its exercises are cardio, not because its
sets were extracted into a run file. That keeps the sets where the user entered
them and keeps invariant 3 intact.

The backup is still worth taking because the activation touches the run index,
but it is a belt-and-braces check: the real copy is the unchanged stores, so a
failed backup can skip the step without stranding data. Keeping the previous
build compatible is free — it reads the same bytes and ignores the marker.

## Consequences

- In this repo "migration" means activation. A future reader will find a
  migration ticket whose answer is "write nothing"; this ADR is why.
- The activation marker can never gate the UI. It records that the backup and
  index check happened, not that the model is available.
- Rollback is a downgrade, not a reverse write; the marker and backup are
  diagnostic. Deleting the marker re-runs the activation.
- `migratedFrom` stays payload detail. The Activity carries no provenance field,
  and the run detail remains the only place it is shown.
- A future unified store is a separate decision with its own migration; this ADR
  does not take it.
- Restore and backup lifecycles remain per store until the lifecycle ticket
  unifies them; the activation does not depend on that.

## Alternatives considered

- **Rewrite the gym blob into a normalized shape.** A real migration, but it
  contradicts the frozen-format decision, adds a destructive step, and needs a
  reverse migration for rollback.
- **Cut over to one new store, old ones read-only for a release.** Cleanest
  long-term model, but it changes both formats, needs a downgrade path, and
  makes the migration the riskiest part of the feature.
- **Extract cardio exercises into run files.** Makes one shape for cardio, but
  moves data the user entered as sets, duplicates the outdoor migration's job,
  and breaks the "old stores readable" promise.
- **Ship a downgrade migration.** Only necessary if the step writes; it does not.
- **Restore the backup on rollback.** Destructive and unnecessary when the stores
  were never rewritten.
- **Block startup on a corrupt store.** Safest for totals, but makes the app
  unusable offline because of one bad file; degrading to the other kind is the
  existing repository rule.
