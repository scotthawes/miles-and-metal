---
id: 08-lifecycle-unification
title: "Lifecycle: backup, restore, reset and auto-backup"
type: grilling
state: closed
assignee:
blocked_by: [02]
---
## Question

Decide how backup, restore, reset, clear-workouts and the auto-backup trigger
behave once the repository owns both kinds. Today runs are invisible to the
auto-backup digest, survive "reset all data", and restore adds files without
pruning; decide whether the unified model changes that, and what the
user-visible promise is.

The answer is a lifecycle contract the repository must satisfy, including what
happens to activities created before the migration.

## Resolution

Settled 2026-11-07:

- **Auto-backup trigger is parity.** The repository notifies once after a write;
  AutoBackup watches the activity count of both kinds grow and backs up after
  the existing 3 s debounce in workout mode. Edits and deletes do not trigger,
  as today, so a delete cannot rotate a post-delete snapshot over the pre-delete
  copy.
- **The digest covers both kinds.** The repository `digest` (ticket 02) includes
  the gym blob and the run summaries; the CRC is computed from it, so a
  run-only change produces a new zip in the daily and weekly modes too, not only
  on the trigger.
- **Restore replaces both.** Gym data applies as replace today; runs are pruned
  to the zip's set and the index is rebuilt, so a run-aware zip restores exactly
  the backup. The existing test that asserts runs are kept changes.
- **Old zips are versioned, not destructive.** New backups record that they are
  run-aware (a version or runs marker in `gymmane.json`). A zip without it
  restores gym data only and tells the user runs were kept; a run-aware zip,
  even with zero runs, replaces runs.
- **Reset all data clears both.** The run directory and checkpoints are cleared
  with the gym blob, and the activation and outdoor markers are cleared too, so
  a later launch activates on an empty app. The label becomes true.
- **Clear workouts clears both kinds.** A run is an activity; the confirmation
  text names both. Bodyweight, measures and settings stay.
- **Pre-migration activities need no special case.** They are activities on read
  (ADR 0005); backup, restore, reset and clear treat them exactly as new ones.
  The activation marker is not data.
- **The checkpoint is not an activity.** Restore prunes run files by activity id
  and keeps `checkpoint.json`; reset clears it. The index is rebuilt either way.
- **User-visible promise.** Backup includes workouts and runs; restore replaces
  everything it contains; reset all data and clear workouts remove both; a saved
  run is backed up like a workout. Settings text and confirmations say both.

Failure cases checked:

- backup folder unavailable → `failed` is set, local data is untouched, the next
  trigger retries;
- a corrupt run inside a run-aware zip → that run is skipped, the rest restore,
  the index is rebuilt, and the result reports the skip;
- an old zip without the marker → gym data restores, runs are kept, a note says
  so;
- reset never deletes backups already written to the user's folder: it clears
  local data only;
- a restore leaves `checkpoint.json` and an in-progress recording alone.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Lifecycle, Testing),
`docs/adr/0006-backup-lifecycle-is-symmetric.md`, and the map.
