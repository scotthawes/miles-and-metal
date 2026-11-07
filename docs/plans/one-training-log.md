# One training log — the seam over two stores

ADR: `docs/adr/0001-two-stores-one-seam.md` · glossary: `GLOSSARY.md` · spec:
`docs/plans/running/spec.md` (components).

## Why

Adding runs beside the gym log produced two training logs. Every screen read
`fit.sessions`; runs reached History and the day sheet only through bespoke
`FutureBuilder`s, and folding a run into a session would have added sets,
tonnage, quad heat and a distance "PR" the user never lifted. Two stores are
fine — spec invariant 3 keeps runs out of the gym blob — but the app needs one
interface to ask "what did I do".

## What changes

- **`lib/log/activity_entry.dart`** — `ActivityEntry` sealed into
  `StrengthEntry(LoggedSession)` and `CardioEntry(RunSummary)`, each with a
  start, a day and a kind.
- **`lib/log/training_log.dart`** — `TrainingLog`, a `ChangeNotifier` holding
  run summaries, with `entriesOn(day)`, `entriesInMonth(month)`,
  `trainedDaysInMonth(month)` and `monthTotals(month)`. Read-only. Two adapter
  functions come in at construction (`sessions`, `isCardio`); `RunStore`
  hydration is a method.
- **`RunStore.onChanged`** — a static callback fired after `save`/`delete`, so
  the log refreshes without `RunStore` depending on `lib/log`.
- **`main.dart`** — configures the singleton with `fit.sessions` +
  `fit.isCardio`, wires `RunStore.onChanged`, hydrates at startup, and forwards
  gym-store changes into the log.
- **History** — one interleaved month list, run cards visually distinct, month
  totals from `monthTotals` (runs add workouts and moving time, never sets or
  volume). Day dots come from `trainedDaysInMonth`, so a run-only day counts.
- **Day sheet** — cardio rows come from the seam; `runsOnDay` is deleted with
  its test, and a run-only day no longer says "rest day".
- **Progress runs card** — removed. It was a patch from when runs had no home;
  History now answers the same question, so the card (and `week_summary.dart`)
  were deleted by the deletion test rather than kept as a second summary. The
  runs-only list stays reachable from Settings → Training until History grows
  the Runs filter ticket 08 asks for.

## Aggregates

The second pass, after the device showed a run in History but not in the
consistency table:

- `stats_state` gains `_activityDays` (gym days ∪ run days). The heatmap's
  active set, `currentStreak`, `weekMask`, `isDayDone` and `_hasSessionOn`
  read it, so a run-only day is a training day and colours the heatmap at
  level 1 — active without load.
- `hasData`, `totalSessions`, `totalTime`, `averageSession`, `trainedSpan`,
  `sessionsThisWeek` and `sessionsByMonth` count runs. `totalSets`,
  `totalVolumeKg`, `volumeThisWeekKg` and `weekSetCount` do not.
- `_remember`'s stamp includes the run list, so a run invalidates the streaks
  and heat memo instead of waiting for a gym session.
- Consumers rebuild on `Listenable.merge([fit, TrainingLog.instance])`. The log
  does **not** forward fit notifications: doing so rebuilt a sheet's subtree
  while it was being deactivated, which tripped `InheritedElement`'s
  `dependents is empty` assertion.

## Out of scope

Share cards, sticker, report, Strava export and Health Connect still read
`fit.sessions`. Backup/restore/reset remain per store (candidate 3 in the
review). Writes never cross the seam.

## Tests

`test/training_log_test.dart`: run-only day is trained; day order; 23:50 run
stays on its day; month totals count runs as workouts and time only; a gym-only
month matches the store; runs outside the month excluded; newest-first month
list; unreadable index degrades to gym-only; an all-cardio session classifies as
cardio. `test/training_log_stats_test.dart`: a run counts as a session, streak day and
done day; adds time but no sets or tonnage; is active on the heatmap; counts in
the year grid; leaves gym numbers untouched. Plus the existing detail and
week-summary tests.
