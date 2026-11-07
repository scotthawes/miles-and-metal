---
id: 01-activity-model-contract
title: "Activity model: identity, kind and payload contract"
type: grilling
state: closed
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

## Resolution

Settled 2026-11-07:

- **Identity is derived**, `kind:startMs`, with no id written to either store
  (ADR 0002). A run keeps its stored id on its payload.
- **Shared fields** are start, duration, name, note, average and max heart rate.
  Samples and zone time stay in the cardio payload.
- **Duration** is moving time for cardio and the whole session for strength;
  elapsed time belongs to the cardio payload.
- **Classification**: all-cardio session is cardio, mixed is strength, empty is
  strength.
- **Empty session** stays an activity: counts as a session and as time, adds no
  sets or volume.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Implementation Decisions) and
`GLOSSARY.md` (Activity, payload, shared metric, moving time).
