---
id: 04-shared-metrics-contract
title: "Shared metrics contract for summaries"
type: grilling
state: closed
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

## Resolution

Settled 2026-11-07:

- **The vocabulary is closed and scoped.** A summary may total only `duration`
  (shared, seconds), `distance` (cardio-only, metres), `volume` (strength-only,
  kilograms), `sets` (strength-only, count), `averageHeartRate` and
  `maxHeartRate` (shared fields, bpm), `activityCount` (shared, entries) and
  `trainedDays` (shared, distinct day keys). Each metric names a scope, a
  canonical unit and an aggregation rule; adding one is a deliberate act.
- **Heart-rate time is not a metric.** Average and max HR are shared fields;
  samples and zone time stay in the cardio payload and no summary aggregates
  time-in-zone. This corrects the spec's shared-metric line: strength records
  no samples, and the seam holds run summaries without zone seconds.
- **Scope makes mixed series impossible.** A chart series names exactly one
  metric, and a kind-specific metric requires a kind filter. Volume and
  distance cannot share a series because no series can hold two metrics.
- **The call is a metric enum plus a per-kind adapter.** The adapter supplies
  readings of `(ActivityMetric, value)` for what its activity can truthfully
  supply; `SummaryMetrics.of(activities)` applies the aggregation once; the
  surface owns label, display unit and formatting. The domain carries canonical
  units — seconds, metres, kilograms, count, bpm — never display strings.
- **Absent is not zero.** A metric is present only when at least one activity
  supplied it; totals skip absent readings, averages divide by recorded values
  only, and an empty range reports count and duration as zero with everything
  else absent. A cardio-only week has no volume, not 0 kg.
- **Duration is the activity's field, not a per-kind computation.**
  `durationSec` is moving time for a recorded cardio payload and whole-session
  time otherwise; an all-cardio gym session has no moving/elapsed split, so its
  whole-session duration stands.
- **An all-cardio gym session contributes distance from its set `km`** when any
  set records one, and contributes no sets or volume. Its HR fields count when
  recorded. The cardio adapter reads both payload shapes.
- **Derived numbers stay out.** Pace, speed, e1RM and other per-activity
  formulas are computed by the surface from present readings. Range aggregation
  is declarative (sum, maximum, mean, entry count, distinct days) and applied by
  one fold, so no two surfaces can disagree.

Cases checked:

- **Run-only day** — activity count 1, trained days 1, duration moving,
  distance metres, volume and sets absent, HR present only if recorded.
- **All-cardio session** — activity count 1, trained days 1, duration the whole
  session, distance from set `km`, sets and volume absent, HR when recorded.
- **Mixed day** — activity count n, trained days 1, shared metrics summed,
  distance from cardio only, volume and sets from strength only, never a
  combined load.

Note for implementation: the current `ActivityEntry` types every gym session as
`StrengthEntry` and derives `kind` from the payload class, so an all-cardio
session is still strength at the seam. The model must carry `kind` independently
of payload shape; the adapter, not the sealed entry subclass, decides which
metrics count.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Domain, Metrics, Summary
layer), `GLOSSARY.md` (Metric, shared metric, activity count, trained day),
`docs/adr/0003-activity-metrics-are-a-closed-vocabulary.md`.
