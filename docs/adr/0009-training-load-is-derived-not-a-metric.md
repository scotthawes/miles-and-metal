# ADR 0009 — Training load is derived in the log seam, not a summary metric

Status: accepted 2027-01-02
Context: runner stories US-HM3/US-M4 and requirement FR-RUN-17 ask for a
training-load/freshness trend (CTL/ATL/TSB-style, weekly load, spike flag),
and US-HM2/FR-RUN-08 ask for injury-aware adjustment. ADR 0003 closed the
summary-metric vocabulary and states a mixed range shows volume and distance,
"never a combined load". The hybrid-athlete work deliberately deferred a
cross-kind load (TRIMP/sRPE). This ADR records the narrower decision that
closes #69 without reopening the metric vocabulary.

## Decision

- **Load is computed, not totalled.** `lib/log/training_load.dart` derives a
  daily load per activity from the training log: minutes × intensity, where
  intensity is the fraction of heart-rate reserve from the activity's recorded
  average heart rate (clamped 0–1), or a stated default of 0.7 when no average
  heart rate was recorded. No activity is invented: a zero-duration activity
  loads zero.
- **CTL/ATL/TSB are standard exponentially weighted averages** over calendar
  days (rest days decay both): chronic τ=42 days, acute τ=7 days, form is
  yesterday's fitness minus fatigue. The series is seeded with the first
  logged day's load so steady training does not read as a spike. A spike is
  flagged when fatigue exceeds 1.3× fitness and the series spans at least 28
  days; a stale week is a load-free last 7 days after training exists.
- **No new `ActivityMetric`.** Summaries keep ADR 0003's closed vocabulary and
  absence rules untouched; a chart series still names one metric. Load lives
  beside the log seam and reads activities through the same adapter
  (`readingsOf`), so neither payload shape leaks.
- **Injury back-off is a scaled run target, not a plan rewrite.**
  `InjuryBackOff` (week 1: 50%, week 2: 70%, week 3: 85%, then restored) scales
  the adaptive run targets — programme week targets and the legacy running
  block's weekly target — and scales the target a week is judged against, so
  a cut week met at its cut target is met. The flag is user-set (load card,
  or the calendar's existing Injury day-off mark) and deliberately does not
  touch strength targets.
- **Estimates carry no medical claim.** The card's copy states it is an
  estimate, not medical advice (requirements-runners.md §5 non-goal).

## Why

- Duration is the one truthful field both kinds always carry; heart rate
  refines it when recorded. The 0.7 default is a stated modelling assumption
  (near the top of zone 2 by the app's own zone cuts), not hidden data.
- Seeding keeps the ratio meaningful for a new user's steady weeks instead of
  flagging every consistent beginner around week seven.
- Cutting the judgement target with the displayed target is what makes the
  back-off safe to apply inside the existing adaptive engines: no double
  penalty, no separate injury plan to keep in sync.

## Consequences

- ADR 0003's "never a combined load" now applies to summary totals only; the
  derived load is the one sanctioned cross-kind number, and surfaces must not
  render it as a metric slot beside volume/distance.
- The load series is bounded: the state getter reads the trailing 365 days,
  so a longer history still converges (τ=42 ⇒ the seed is negligible) but a
  spike older than the window is not shown.
- An injury flag is stored state in the settings blob (`injuryFrom`), so
  backup/restore carries it like the other adaptive state (ADR 0006).

## Alternatives considered

- **A new shared `load` metric in `ActivityMetric`.** Rejected: it would need
  an aggregate and unit story for absent heart rates and would break the
  "one metric per series" rule that keeps mixed-unit charts impossible.
- **Distance-based load (km) for runners only.** Rejected: it says nothing
  about lifting weeks in a hybrid build, which is the population asking.
- **Session-RPE (duration × rating).** Rejected: the app collects no session
  rating for runs, and a strength set-level RPE is optional; the model would
  be absent for most logged training.
- **Cutting strength targets during injury too.** Rejected: FR-RUN-08 is about
  run volume; an upper-body injury flag cutting every lift would be wrong and
  surprising.
