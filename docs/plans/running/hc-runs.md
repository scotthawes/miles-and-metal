# Health Connect write-back for runs

Ticket: `docs/plans/running/issues/09-export-healthconnect.md` · spec:
`docs/plans/running/spec.md` ("Export | … Health Connect write-back with
distance and duration").

## Why

Gym sessions already write to Health Connect when write-back is on. A run does
not, so the health platform sees the lift and misses the run — including a
treadmill run, which has no GPX to fall back on.

## What changes

- **`HealthBridge.kt`** — `writeRun` inserts an `ExerciseSessionRecord` for the
  run and, when the run has distance, a `DistanceRecord` covering the same span
  (its constructor takes a `Length`, not a double). `deleteRun` removes both by
  their client record ids. Distance needs `WRITE_DISTANCE` as well as
  `WRITE_EXERCISE`; the manifest declares it, the permission map names it, and
  the write guard requires it only when the run has distance.
- **`lib/services/health_metrics.dart`** — `writeRun` and `deleteRun` on the
  channel.
- **`lib/state/health_state.dart`** — `healthSaveRun` writes only when
  write-back is on and the run is not already written or migrated; it returns
  the run carrying the client id. `update: true` re-writes an existing id, which
  is the edit and undo path. `healthForgetRun` deletes the records.
- **`lib/runs/model/run_session.dart`** — `withHcRecordId`, the one addition to
  the frozen model; the field and the schema already existed.
- **`lib/runs/run_controller.dart`** — an `onSave` hook runs before the run is
  stored, so the client id is saved with the run instead of being lost; an
  `onForget` hook removes the record again if the store write fails, and
  `finish()` returns the saved run.
- **`lib/runs/ui/run_screen.dart`** — passes `fit.healthSaveRun`.
- **`lib/runs/ui/run_detail_screen.dart`** — deleting a run also deletes its
  Health Connect records.

## Decisions

- **Distance is its own record.** Health Connect does not carry distance inside
  an exercise session; the session and the distance record share one client id
  plus a `-distance` suffix, so a delete removes both and a retry cannot double
  the session.
- **Write-before-save.** The id has to survive in the run blob; writing first
  and saving the returned run is the only order that keeps `hcRecordId` with the
  run it names.
- **Guards are the ticket's.** No write when write-back is off, when the run
  already has an `hcRecordId`, or when it was migrated from the outdoor-cardio
  conversion; those runs were not recorded as runs.
- **Treadmill is a treadmill.** A manual source writes the treadmill session
  type and the manual recording method; a ride writes biking.
- **Edits and undo re-write the same client id.** The run detail and the undo
  snackbar call `healthSaveRun(update: true)` before storing, so the session
  keeps one client id and a rename does not duplicate it. Health Connect's
  insert with an existing client id is an update; the device pass confirms it.
- **Write-back needs both write permissions.** Write-back is enabled only when
  `WRITE_EXERCISE` and `WRITE_DISTANCE` are both granted; a run without distance
  still needs only the first.

## Tests

- `test/run_health_test.dart`: a write carries the distance, type and manual
  flag and returns the id; a treadmill maps to treadmill/manual; a second write
  is skipped; a migrated run and write-back off make no call; delete names the
  record.
- Full `flutter test` and `flutter analyze`; the platform side needs the device
  pass with Health Connect installed.
