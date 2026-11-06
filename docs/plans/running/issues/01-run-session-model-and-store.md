# 01 — RunSession model, store and migration

**Blocked by:** none
**Size:** L

## Outcome

Runs exist as data before any sensor code does. A run can be created, saved,
listed, loaded and deleted, and old outdoor cardio sessions have become runs.

## Scope

- `RunSession` model with schema `v: 1` per `spec.md`, including route, HR
  stream, splits, laps, interval snapshot, zone time.
- `RunStore`: atomic write (temp + rename), load, delete, list via
  `index.json`, rebuild index from disk when missing or corrupt.
- Storage in `getApplicationDocumentsDirectory()/runs/`.
- Migration from logged `outdoor-run` / `outdoor-cycling` exercises, idempotent,
  guarded by `runsMigratedV1`; removes the exercise and a now-empty session.
- Include `runs/` in `backup_zip.dart` export and restore.

## Out of scope

Recorder, UI screens, zones, export formats.

## Acceptance

- Round-trip a run with 3,600 route points and 3,600 HR samples without loss.
- Killing the process mid-write leaves the previous run intact and readable.
- Deleting `index.json` repopulates it from the files on next launch.
- Migration run twice produces the same result as once.
- A migrated run shows correct distance, duration and `migratedFrom`.
- Backup zip includes runs; restore recreates them byte-for-byte.

## Tests

Unit: JSON round-trip with nulls and empty streams; atomic-write failure
simulation; index rebuild; migration idempotency; backup/restore of a runs dir.

## Touch points

`lib/models/`, new `lib/runs/store/run_store.dart`, `lib/services/backup_zip.dart`,
`lib/state/fit_state.dart` (one new mixin), `test/`.

## Migration duration

Found in review: a migrated cardio run took its duration from the session's
total, so a 45-minute gym session holding two 5-minute cardio sets became a
45-minute run. The run now sums its sets' seconds, starts that much before the
session's end, and falls back to the session length only when no set recorded a
time — which is what older cardio entries without `sec` need.
