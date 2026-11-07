---
id: 07-progress-charts-without-mixed-units
title: "Progress charts without mixed units"
type: grilling
state: closed
assignee:
blocked_by: [04]
---
## Question

Decide what Progress shows when half the training has no tonnage: which series
stay (volume), which are added (duration, distance, per-kind time), how a
kind filter works, and what the "training load" story is when no cross-kind
load metric exists.

Consider the charts already there — volume 30d, consistency heat, muscle map,
strength radar, PRs — and say for each whether it stays strength-only, gains a
cardio sibling, or becomes kind-neutral. The answer is a chart-by-chart
decision.

## Resolution

Settled 2026-11-07:

**Shape.** Progress keeps one destination and gains a segmented **All /
Strength / Cardio** filter. All shows shared totals and both kind blocks;
Strength and Cardio narrow every card and series. No series ever holds two
metrics, and the filter is the only way to read either story.

Chart by chart:

| Card | Decision |
| --- | --- |
| Volume 30d (hero) | Strength-only. The hero metric follows the filter: training time in All, volume in Strength, distance in Cardio. Bodyweight stays beside it in every view. |
| Consistency heatmap, streak, weekly goal | Kind-neutral always. A day is trained if either kind happened; the filter does not change it. Intensity keeps the existing gym-volume ramp, a cardio day is active at level 1, and the legend must not imply a cross-kind load. |
| All-time totals | Activity count and time are kind-neutral; sets and lifted are strength-only and appear under All and Strength. |
| Weekly bars (sets per day) | Strength-only; hidden in Cardio. |
| Week insights | Strength-only; hidden in Cardio. |
| Muscle map, untrained, recovery | Strength-only; hidden in Cardio. |
| Muscle radar | Strength-only; hidden in Cardio. |
| 1RM trend | Strength-only; hidden in Cardio. |
| Structural balance | Strength-only; hidden in Cardio. |
| Personal records | Exercise and set PRs stay and appear under All and Strength. Runs do not join the PR card in this effort; run bests need their own model (fastest 5k needs splits). |
| Readiness (sleep and energy) | Kind-neutral, because it describes the athlete rather than an activity; unchanged. |
| Timeline photos, measures, Health | Kind-neutral; unchanged. |
| Cardio series (new) | Distance 30d, a pace trend from distance and moving time, and a per-run average-HR trend. All from `RunSummary`; no zone distribution, which would need every payload. |
| Time by kind (new) | One duration series with strength and cardio segments: one unit, two categories. Lives in All; there is no combined volume or distance series. |
| Training load | No cross-kind load number and no duration-as-load proxy. Progress reports time, activity count and per-kind measures; one line states that load is not comparable across kinds and is deliberately absent. |

All is not a third kind: it is the neutral block plus both kind blocks, and it
never sums two units into one series. An empty kind — no runs yet, no lifts yet
— hides that kind's cards rather than rendering zeros.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Summary layer, Testing
Decisions), `GLOSSARY.md` (load), and the map's fog (run bests deferred).
