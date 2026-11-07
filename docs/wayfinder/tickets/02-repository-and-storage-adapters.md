---
id: 02-repository-and-storage-adapters
title: "Repository interface and storage adapters"
type: grilling
state: open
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
