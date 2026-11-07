---
id: 01-activity-model-contract
title: "Activity model: identity, kind and payload contract"
type: grilling
state: open
assignee:
blocked_by: []
---
## Question

What exactly is an `Activity`? Decide its identity (a stable id, and what makes two
activities the same one), its shared fields (start, duration, kind, name, heart
rate, note), the boundary between shared fields and payload, and the two payload
contracts (strength sets; cardio route/splits/laps/samples/zones).

Consider the cases the current code already has: a gym session whose duration is
the whole workout, a treadmill session carrying `km` per set, a migrated
`outdoor-run`, a live run with moving versus elapsed time, and a session that
crosses midnight. Say which of these fields belongs to the Activity and which to
the payload, and what `duration` means for each kind.

Constraints: `docs/adr/0001-two-stores-one-seam.md` (two storage adapters),
spec invariant 3 (runs never enter the gym blob), upstreamability.

Answer should be a short contract that a repository and a summary component can
both be written against.
