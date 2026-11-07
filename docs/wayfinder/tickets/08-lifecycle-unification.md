---
id: 08-lifecycle-unification
title: "Lifecycle: backup, restore, reset and auto-backup"
type: grilling
state: open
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
