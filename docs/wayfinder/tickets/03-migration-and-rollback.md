---
id: 03-migration-and-rollback
title: "Migration and rollback into the unified model"
type: grilling
state: open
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
