---
id: 03-migration-and-rollback
title: "Migration and rollback into the unified model"
type: grilling
state: closed
assignee:
blocked_by: [01, 02]
---
## Question

Decide how existing data becomes Activities: when the migration runs, how it is
guarded and made idempotent, how `LoggedSession` and `RunSession` map into
payloads (including the cardio exercises that currently live inside gym
sessions), what happens to the old stores during the read-only release, and how
a user or a developer rolls back.

Reconcile it with the existing one-way `migrateOutdoorCardioOnce` migration and
with `migratedFrom`, and say what the zip backup must contain for the migration
to be safe to run.

The answer is a migration plan with its failure cases, not code.

## Resolution

Settled 2026-11-07. The step is an **activation**, not a data migration.

- **No data migration.** Activities are derived on read from the two unchanged
  stores. The one-shot step takes a backup, validates or rebuilds the run index,
  and records `hybridModelV1`. It writes no session, no run and no new store.
- **Timing and guard.** After `fit.loadFromStore()` and after
  `migrateOutdoorCardioOnce()`, before first paint. The marker lives in the
  prefs notes. A fresh install records it without a backup; an upgrade takes
  one first. A missing marker means "retry next launch", never "run the old
  UI": the model is derived, so the gate never blocks it.
- **Backup.** The existing `buildBackupZip()` immediately before the step. It
  already contains `gymmane.json` (sessions) and `runs/<id>.json` (each run)
  plus media. If it fails the step does not run and the marker stays unset. It
  goes through the existing auto-backup rotation and is a belt-and-braces
  check, not the only copy, because nothing is rewritten.
- **Cardio inside sessions.** Classified, never extracted. An all-cardio session
  is cardio at read time and its sets stay in the gym blob; mixed and empty
  sessions are strength. `migrateOutdoorCardioOnce` for
  `outdoor-run`/`outdoor-cycling` remains the only data-moving migration.
- **Provenance.** `migratedFrom` stays on the run payload and is visible in run
  detail. The Activity adds no provenance field.
- **Rollback.** Install the previous build: both stores are byte-identical and
  it reads them as before. The marker and backup are diagnostic; deleting the
  marker re-runs the activation on a later build. No downgrade migration, no
  restore-on-rollback.
- **Failure.** Degrade: a corrupt store is skipped, the other kind still
  renders, the marker stays unset and the step retries next launch. It never
  rewrites good data.
- **Outdoor migration.** Runs first and unchanged under `runsMigratedV1`. The
  new step waits for it and records only the activation under its own marker. A
  fresh install sets both.

Failure cases checked:

- backup fails → step skipped, marker unset, app starts on the unchanged stores;
- run index unreadable → rebuild by scanning `runs/`; if that also fails, cardio
  degrades and the marker stays unset;
- gym blob corrupt → sessions empty, cardio works, marker unset;
- interrupted after the marker → nothing to redo, the model is derived;
- an old zip is restored → the two markers stay independent, and a restored
  `runsMigratedV1` prevents re-extraction;
- the previous build runs → it ignores the marker and reads the stores.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Migration and rollback),
`docs/adr/0005-the-model-is-a-projection.md`, and the map.
