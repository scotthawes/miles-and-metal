---
id: 04-shared-metrics-contract
title: "Shared metrics contract for summaries"
type: grilling
state: open
assignee:
blocked_by: [01]
---
## Question

Decide what every summary may compute from an Activity, and what it must not:
duration semantics per kind (moving for cardio, whole session for strength),
session and day counts, heart-rate time and zones, and the rule that volume and
distance never mix in one series.

Then say how a summary asks for a metric so that a strength card and a cardio
card can share a layout: a metric descriptor (label, value, unit) produced by
the activity, or a per-kind adapter the summary calls. Consider a run-only day,
a session with only cardio exercises, and a mixed day.

The answer is the metrics vocabulary plus the shape of the call, not UI.
