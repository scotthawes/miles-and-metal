# Hybrid stage 4 — share cards, sticker and report on the seam

Spec: `docs/plans/hybrid-athlete/spec.md` (Summary layer, stage 4) · ADR:
`docs/adr/0004-upstream-boundary-is-delegation.md` · seam:
`docs/plans/one-training-log.md`.

## Why

The seam landed in stage 1, Home/History in stage 2 and Progress in stage 3.
`one-training-log.md` records what stayed behind: "Share cards, sticker, report,
Strava export and Health Connect still read `fit.sessions`". So a run raised the
streak, the heatmap and the History month card, but not the week dots on a
sticker, the sessions tile on a share card, or the workouts total in the report.
Where those surfaces did read runs they read a raw fold, so a cardio-only range
was indistinguishable from a zero: a 40 km week could show `0 kg` lifted.

This stage moves the four report surfaces onto the repository and the metric
fold, with the absence rule the rest of the app already uses.

## What changes

- **`lib/log/training_log.dart`** — `strengthSessionsInRange`,
  `strengthTotalsInRange` (the strength-only sets/tonnage fold, beside
  `monthTotals`) and `earliestActivityDay`. Classification and aggregation stay
  in the seam.
- **`lib/log/ui/activity_readings.dart`** — the shared formatters
  (`distanceText`, `volumeText`, `paceTextOf`) and `absentValue`, so a metric's
  absence and its display units are decided once.
- **`lib/log/ui/sticker_stats.dart`** — the per-session kind adapter: time /
  volume / sets for a strength session, time / distance / pace for a
  cardio-classified one, plus the subline and footer the layouts print.
- **`lib/log/ui/today_summary.dart`** — reads the shared formatters instead of
  its own guards; a cardio-classified session is labelled with the shared time
  metric, not "moving".
- **`lib/state/report_state.dart`** — `RangeReport` reads
  `TrainingLog.metricsInRange` for the shared totals (activity count, duration,
  trained days) plus `distance`, and the seam for the strength sets, tonnage and
  sessions. `activities` replaces `sessions` (the name was the bug: it promised
  strength sessions), and `hasStrength` records whether the strength metrics are
  present. `prev` compares like with like.
- **`lib/widgets/report_sheet.dart`** — the range tiles show the hybrid activity
  count, the strength sets and volume, `—` for an absent strength metric, and a
  cardio distance line when the range has distance. The date picker's first day
  comes from `earliestActivityDay`, and the CSV button is hidden when there is
  nothing it can export.
- **`lib/services/report_pdf.dart`** — the PDF shares the hybrid count and time,
  renders `—` for absent sets/volume and still prints no cardio rows.
- **`lib/widgets/share_cards.dart`** — the streak card's 30-day volume and the
  body card's weekly sets read the fold for their window and show `—` when the
  window has no strength. Shared counts and the trained span keep their existing
  hybrid getters.
- **`lib/screens/sticker_screen.dart`** — the streak body's week dots come from
  `TrainingLog.activityDays`, so a run-only day lights up. The workout body
  renders `StickerStats`, so the screen carries no kind switch.

## Decisions

- **Export stays strength-only.** The CSV rows are the strength-classified
  sessions (a cardio-classified gym session no longer leaks into the workouts
  file), and the FIT path and Health Connect are untouched — the spec's explicit
  out-of-scope item. The PDF is a report surface, not an export: it counts runs
  in the shared totals because those totals are truthful, but it emits no run
  rows and no distance.
- **The activity count is labelled `SESSIONS`,** not `WORKOUTS`: the number now
  counts runs, and the spec's story is that a run counts as a training session.
  Reusing the existing key avoids 17 untranslated ARBs.
- **Absence renders as `—`, not zero,** matching the History month card and the
  Profile totals. `absentValue` is the one spelling of that sentinel.
- **The share card keeps its established windows.** The streak card's third slot
  is 30-day volume today; it stays a 30-day window, now read from the fold so an
  absent value is distinguishable from `0 kg`.
- **The sticker stays per-activity.** A run has no `LoggedSession` and the app
  only offers the sticker for a finished gym session, so the body keeps its six
  layouts. The kind adapter lives in `lib/log/ui/`; the screen delegates.
- **Boundary.** `report_state`, the sheet, PDF, share cards and sticker are the
  spec's delegation files. Each reads `lib/log/`; the fold, classification and
  formatting rules live there. `report_state` keeps only the report-specific
  lift and record walk over the sessions the seam returns.

## Surface diff

`git diff --stat feat/running` for the shared files, as ADR 0004 asks:

```
 lib/log/training_log.dart           | 40 ++
 lib/log/ui/activity_readings.dart   | 13 ++
 lib/log/ui/sticker_stats.dart       | 58 ++
 lib/log/ui/today_summary.dart       | 24 +-
 lib/screens/sticker_screen.dart     | 48 +-
 lib/services/plan_pdf.dart          |  1 +
 lib/services/report_pdf.dart        | 10 +-
 lib/state/fit_state.dart            |  1 +
 lib/state/report_state.dart         | 54 +-
 lib/widgets/report_sheet.dart       | 26 +-
 lib/widgets/share_cards.dart        | 21 +-
```

Each shared-file hunk is an import, a wiring line, a route entry or a
one-expression delegation: `fit_state` gains an import of the metric vocabulary;
`plan_pdf` an import of the formatters; `sticker_screen` holds `StickerStats`
and `activityDays`; `report_sheet` reads `earliestActivityDay`, the metrics and
the formatters; `share_cards` reads two windows; `report_state` reads the seam.
The kind switches, aggregations and display units are in `lib/log/`.

## Tests

- `test/log/report_summary_test.dart` (unit): a run-only range reports one
  activity, its moving time and distance, no sets or volume, `hasStrength`
  false and is not empty; a strength-only range reports no distance; a mixed
  range keeps them apart; an all-cardio session adds distance but no strength;
  the previous period compares activities with activities and strength with
  strength.
- `test/log/report_summary_test.dart` (widgets): the report sheet renders `—`
  for an absent strength metric, names the distance and hides the CSV button; a
  cardio-only streak share card shows `—` for volume while counting the run; a
  strength week still shows its sets; a gym session on one day plus a run on
  another lights two week dots (the pre-change loop over `fit.sessions` counted
  one); the sticker labels both kinds from `StickerStats`.
- `test/report_test.dart` reads `activities` instead of `sessions`; its cases
  are unchanged. `test/i18n_test.dart` is untouched — no new keys.
