---
id: 02-repository-and-storage-adapters
title: "Repository interface and storage adapters"
type: grilling
state: closed
assignee:
blocked_by: [01]
---
## Question

Given the Activity contract, decide the repository interface and the adapter
split: which methods the domain asks for (today, day, month, week, range, by id,
save, delete), which adapter owns writes for each kind, how the index stays
fresh (notification, digest, or cache), and where the seam sits relative to
`TrainingLog` and `RunStore`.

Include the failure modes already known: an unreadable run index, a corrupt
session blob, a save that must invalidate a memoised aggregate, and the
constraint that the repository is the only place that knows two stores exist.

The answer is an interface listing plus the adapter responsibilities, not
implementation.

## Resolution

Settled 2026-11-07:

- **Interface**: reads `activitiesOn(day)`, `activitiesInMonth`,
  `activitiesInWeek`, `activitiesInRange`, `activityById`; writes `save`,
  `delete`; lifecycle `digest`, `clear`, `replaceAll`, `hydrate`. No query
  object.
- **State**: gym sessions read live from the existing session list; run
  summaries cached, because they come from files. Only the run cache refreshes.
- **Writes**: the repository owns both, delegating to each store. Callers stop
  touching stores directly.
- **Notification**: persist, then update the cache, then notify once.
- **Identity clash**: `save` rejects a duplicate kind+start and reports it;
  import merges explicitly.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Repository, Storage adapters).
