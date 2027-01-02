# ADR 0003 — Activity metrics are a closed, scoped vocabulary

Status: accepted 2026-11-07 (the "never a combined load" consequence is
scoped to summary totals by ADR 0009, which sanctions one derived training
load in the log seam; this vocabulary is unchanged)
Context: the hybrid-athlete spec, wayfinder ticket "Shared metrics contract for
summaries", and ADR 0001 (two stores, one seam).

## Decision

Every summary totals the same closed set of `ActivityMetric` values, each
declaring a scope (`shared`, `strengthOnly`, `cardioOnly`), a canonical unit
(seconds, metres, kilograms, count, bpm) and an aggregation rule (sum, maximum,
mean, entry count, distinct days):

| metric | scope | unit | aggregate |
| --- | --- | --- | --- |
| duration | shared | seconds | sum |
| distance | cardioOnly | metres | sum |
| volume | strengthOnly | kilograms | sum |
| sets | strengthOnly | count | sum |
| averageHeartRate | shared | bpm | mean |
| maxHeartRate | shared | bpm | maximum |
| activityCount | shared | count | entries |
| trainedDays | shared | count | distinct days |

A per-kind adapter supplies readings of `(ActivityMetric, value)` for what its
activity can truthfully supply. One fold, `SummaryMetrics.of(activities)`,
applies the aggregation. Surfaces own labels, display units and formatting.

A metric is **absent** when no activity in the range supplied it, and absence is
never rendered as zero. A chart series names exactly one metric; a kind-specific
metric requires a kind filter.

## Why

One layout can render both kinds only if the summary does not need to know which
numbers a kind has. A closed vocabulary gives the layout fixed slots and lets
the adapter leave a slot empty: the strength card fills volume and sets, the
cardio card fills distance, and neither surface switches on payload shape. If
activities produced display strings, the domain would take on localisation,
every surface would be stuck with one presentation, and a card could not choose
a different density or unit without reimplementing the metric.

Name, note and heart-rate fields are shared, but a shared *field* is not
automatically a shareable *number*. Time in heart-rate zones is recorded only on
a cardio payload (strength stores no samples), and the seam holds run summaries
without zone seconds, so a shared "heart-rate time" would be either a lie or a
recording feature. Zone time therefore stays detail.

Absence matters because the alternative invents data: a mixed month with one run
and one lift has a real volume and a real distance, but a cardio-only month has
no volume at all, and a run that recorded no HR has no average heart rate. Plain
sums with missing-as-zero would render "0 kg" beside a week of running and make
the lifting numbers dishonest — the exact failure the hybrid model exists to
prevent. Scoping the metric additionally makes the mixed-unit chart impossible
by construction rather than by discipline.

Canonical units (seconds, metres, kilograms) match storage and keep the
display-unit choice where it belongs: the UI already converts kg/lb and km/mi,
and units are a user setting, not a property of an activity.

## Consequences

- Adding a metric is a deliberate change to three fields (scope, unit,
  aggregation), not a new getter on a card.
- Every surface must render absence rather than printing zero; the fold reports
  `null`, and the presentation layer decides between a dash, a hidden slot and a
  "not recorded" label.
- A cardio-only range has no volume and a strength-only range no distance; a
  mixed range shows both, never a combined "load".
- Average and max HR are shared fields. Average HR across a range is the mean of
  the recorded activities' averages, and max HR the maximum of their maxima;
  neither is a substitute for zone time.
- A cardio-classified gym session supplies distance from its set `km` when
  present, and no sets or volume; the cardio adapter reads both payload shapes.
- Pace, speed, e1RM and similar per-activity formulas stay at the surface. They
  are not metrics because no single canonical value exists without a chosen
  denominator.
- The current `ActivityEntry` still equates kind with payload class; the model
  must carry kind independently, with the adapter deciding which metrics count.

## Alternatives considered

- **Activities produce display descriptors (label, value, unit).** Rejected:
  puts localisation and formatting in the domain, freezes one presentation for
  every surface, and makes absence indistinguishable from a zero-valued
  descriptor.
- **Typed per-kind value objects (`StrengthMetrics`, `CardioMetrics`).** Rejected:
  the summary must switch on kind to read them, which is two layouts and leaks
  payload shape into the surface the component exists to hide.
- **Missing values as zero.** Rejected: a run would contribute 0 kg to volume,
  and an unrecorded heart rate would read as a measured zero.
- **Convention and per-chart tests instead of metric scope.** Rejected: the rule
  disappears the moment someone adds a chart, and the failure is a plausible-
  looking line, not an exception.
- **Existing display units (km) in the contract.** Rejected: storage already
  holds metres, and a domain that returns kilometres has baked in one user's
  unit setting.
