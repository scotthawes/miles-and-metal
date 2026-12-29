# Progress extraction and the routed hybrid screen

ADR: `docs/adr/0004-upstream-boundary-is-delegation.md` · spec:
`docs/plans/hybrid-athlete/spec.md` (Summary layer, stage 3 and the
single-replacement rule) · seam: `docs/plans/one-training-log.md`.

## Why

Stage 3 put the All / Strength / Cardio filter, the filter-following hero and
the kind blocks into `lib/screens/progress_screen.dart` in place. The ADR's
boundary allows that only as a stopgap: Progress is the one screen whose
composition changes rather than its data source, so it is replaced — after a
mechanical extraction of its private cards — by a hybrid screen under
`lib/log/ui/`. Left in place, a 3,300-line upstream screen carries fork-only
kind logic that no upstream reviewer can separate.

## Step 1 — mechanical card extraction

`lib/widgets/progress/` receives the cards the screen composes, moved without a
behaviour change and made public so both screens can use them:

- `muscle_map_card.dart` — `MuscleMapCard`, the untrained and recovery cards.
- `strength_card.dart` — `StrengthCard` and its relative-strength rows.
- `pr_card.dart` — `PrCard` and `PrThumb` (the thumb is shared by the strength
  card).
- `balance_card.dart` — `BalanceCard`.
- `readiness_card.dart` — `ReadinessCard`.

The extraction is a pure move: same widgets, same layout, same data. The
screen's remaining file imports them and the test suite is the proof.

## Step 2 — the hybrid screen at the route

- `lib/log/ui/progress/progress_page.dart` receives `ProgressScreen`, the
  `progressKind` filter, the header/hero/totals/this-week/insight/setup/
  timeline/measures pieces, the track painter and the heat-tone sheet.
- `lib/app/app_shell.dart` imports the hybrid screen from `lib/log/ui/progress/`
  — a route entry, the one shared-file change this step needs.
- `lib/widgets/progress/log_bodyweight_sheet.dart` receives
  `showLogBodyweightSheet` and its sheet — two callers (the bodyweight sheet and
  the hybrid page), no screen-imported entry point — so the upstream screen does
  not keep fork-only code.
- `lib/screens/progress_screen.dart` keeps what other screens import:
  `showDaySheet` (with its day sheet, logged-row editing and `showEditLoggedSheet`)
  and `showBodyweightSheet` (the bodyweight sheet, which imports the log sheet).
  The hybrid page imports those two entry points by name.
- `lib/log/ui/progress/` is the only place that composes the cards, and the old
  screen class leaves the route.

## Decisions

- **One behaviour change only:** none. Step 1 and step 2 move code; the filter,
  the cards and the sheets are unchanged. The device pass later walks the same
  screen.
- **Names go public where they cross files.** The cards keep their bodies
  verbatim; the widget names lose the underscore, the state classes stay
  private, and each public constructor gains a `super.key`.
- **The heat-tone sheet moves with the screen** because the screen's
  consistency card opens it, and it is private there; the day sheet's
  `showEditLoggedSheet` stays with the day sheet.
- **The sheets imported elsewhere stay in `lib/screens/`** because Home, History
  and Nutrition import them, and moving them would turn one route entry into
  three shared-file edits. The log bodyweight sheet has no such caller and moves
  to `lib/widgets/progress/`, so the screen keeps only the two public entry
  points.
- **`_DayRuns` in the remaining screen still folds `TrainingLog.activitiesOn`
  inline.** It is pre-existing stage-3 hybrid logic carried through untouched;
  routing it through `lib/log/` is a follow-up, not part of this move.

## Tests

No new behaviour, so the existing suite is the gate:
`test/log/progress_filter_test.dart` for the filter, `test/history_test.dart` for
the day sheet, `test/nutrition_test.dart` for the bodyweight sheet, and the full
`flutter test` after each step. Any test file that imports a moved card is
updated with the import only.
