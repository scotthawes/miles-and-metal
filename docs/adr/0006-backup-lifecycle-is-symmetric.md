# ADR 0006 — The backup lifecycle is symmetric and versioned

Status: accepted 2026-11-07
Context: the hybrid-athlete spec, ADR 0005 (the model is a projection), and
wayfinder ticket "Lifecycle: backup, restore, reset and auto-backup".

## Decision

Once one repository owns both kinds, every lifecycle action treats them the
same:

- **Trigger.** A new activity of either kind, debounced like a workout, triggers
  the workout-mode auto-backup. Edits and deletes do not trigger, so a delete
  cannot rotate a post-delete snapshot over the pre-delete copy.
- **Digest.** The repository digest covers the gym blob and the run summaries,
  and the auto-backup CRC is computed from it. A run-only change produces a new
  zip in the daily and weekly modes too.
- **Restore.** Gym data applies as replace today. A run-aware zip also replaces
  runs: files are pruned to the zip's set and the index is rebuilt. A run-aware
  zip with zero runs therefore restores an empty run history.
- **Versioning.** New backups record that they are run-aware (a marker in
  `gymmane.json`). A zip without it restores gym data, keeps current runs, and
  says so. An old backup cannot speak for runs it never contained.
- **Reset.** Clears both stores, the run directory, checkpoints, and the
  activation and outdoor markers. Backups already written to the user's folder
  stay.
- **Clear workouts.** Clears both kinds; the confirmation names both.
  Bodyweight, measures and settings stay.
- **Checkpoint.** `checkpoint.json` is not an activity: restore keeps it, reset
  clears it, and the index rebuilds either way.

Activities created before this work are activities on read (ADR 0005) and need no
special lifecycle case.

## Why

The user stories promise that a saved run triggers a backup, that a restore
gives exactly the backup, and that "reset all data" clears all data. Today each
of those is false for runs: the trigger watches `fit.sessions.length`, the CRC
hashes only the gym blob, restore keeps runs the zip does not contain, and reset
never touches the run directory.

Symmetry is not cosmetic. An asymmetric restore is a data-loss trap in both
directions: a user restoring a backup expects the gym and the run list to match
the snapshot, and a user restoring a *pre-runs* backup expects their runs not to
vanish. Versioning the zip is what lets one action satisfy both: the marker says
whether the backup can speak for runs at all.

Not triggering on deletes is deliberate. A delete is destructive, and a backup
taken immediately after it rotates the pre-delete copy out of a small keep
window — exactly the copy the user would want back.

## Consequences

- The backup format gains a marker; `buildBackupZip` writes it and restore reads
  it. Old zips remain valid and non-destructive.
- The existing test that asserts runs survive a restore must change to the
  versioned rule: an old zip keeps them, a run-aware zip prunes them.
- Restore prunes run files by activity id, never `checkpoint.json` or
  `index.json`; the index is rebuilt after.
- Reset becomes visibly destructive for runs; the confirmation must say so, and
  it clears the markers so a later launch re-activates on an empty app.
- Backup rotation and the user's folder are out of scope: reset and restore
  never delete backups already written.

## Alternatives considered

- **Trigger on every write including deletes.** Broader coverage, but a delete
  backs up the post-delete state and rotates away the pre-delete copy.
- **Keep the gym-only CRC.** Run-only changes would never produce a backup, even
  when the trigger fires.
- **Merge runs on restore.** Today's behaviour: asymmetric, and the restore
  label is not true.
- **Replace unconditionally, including old zips.** Consistent, but an old
  backup silently deletes every run and cannot bring them back.
- **Refuse zips without runs.** Safest for runs, but blocks recovering old gym
  data, which is the main reason old backups exist.
- **Ask the user replace-or-merge per restore.** Two code paths and a choice
  users are not equipped to judge.
- **Reset strength only / clear workouts strength only.** Keeps the current
  scope and the current false label.
