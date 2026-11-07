---
id: 09-upstream-boundary
title: "Upstream boundary and the shared-file edit budget"
type: grilling
state: closed
assignee:
blocked_by: []
---
## Question

Decide which files may change and which must stay upstream-shaped for the hybrid
model to remain upstreamable: new modules versus edits to `fit_state.dart`,
`stats_state.dart`, `home_screen.dart`, `progress_screen.dart`,
`history_screen.dart`, `models/workout.dart`.

Say what happens when a shared screen must render a hybrid summary: adapter in a
new folder, a one-line delegation from the shared screen, or a fork-local
replacement. The answer is a file-level boundary the plan can be checked
against.

## Resolution

Settled 2026-11-07:

**Rule.** Hybrid logic lives in `lib/log/` (with `lib/widgets/progress/` for a
mechanical card extraction). A shared file may gain an import, a wiring line, a
route entry, or a one-expression delegation — never a kind switch, an
aggregation, a formatter or new state. When a shared file needs more, the code
moves to `lib/log/` and the file calls it.

**File boundary.**

| File | Treatment | What may appear |
| --- | --- | --- |
| `lib/log/**`, `test/log/**` | new home | everything hybrid: domain, repository, metrics, summary widgets, Progress |
| `lib/widgets/progress/**` | extraction | the current Progress cards moved unchanged; no behaviour change |
| `lib/models/workout.dart` | frozen | nothing; `LoggedSession` and the blob schema stay (invariant 3) |
| `lib/runs/model/run_session.dart`, store formats | frozen | nothing; the on-disk formats do not change |
| `lib/runs/**` | fork-local | may change freely, except the on-disk formats above |
| `lib/screens/progress_screen.dart` | replaced | after extraction it keeps `showDaySheet` and `showBodyweightSheet`; the screen route points at `lib/log/ui/progress/` |
| `lib/state/fit_state.dart` | adapter | keeps the session store methods; configures the repository; no hybrid rule |
| `lib/state/stats_state.dart` | delegation | each hybrid getter becomes a one-line `SummaryMetrics` read; strength-only getters untouched |
| `lib/screens/home_screen.dart` | delegation | Today and week call the summary component; no conditionals |
| `lib/screens/history_screen.dart` | delegation | already interleaved; later changes are calls only |
| write call sites (session screen, run save, import, delete) | delegation | one call swapped for the repository; no direct store access |
| `lib/main.dart`, `lib/app/app_shell.dart` | wiring | construct and hydrate the repository; add or repoint a route |
| `lib/screens/settings_screen.dart`, `profile_screen.dart`, `share_sheet.dart`, `report_state.dart`, `widgets/home_*` | delegation | one link or one call; no calculation |
| `lib/l10n/*.arb` | additive | new keys only; generated Dart regenerated; no new locale |
| `lib/state/fit_core.dart` | wiring | the memo stamp already includes the run list; no new hybrid rule |

**Writes.** `FitState` and `RunStore` remain the storage adapters. The
repository calls them, persists first, then notifies once; write call sites move
to the repository one call at a time. `FitState` does not learn about runs and
`RunStore` does not learn about sessions.

**Grandfathered seam code.** Two hybrid rules are inline today: `_activityDays`
in `stats_state.dart` and the `TrainingLog` construction in `fit_state.dart`.
Stage 1 moves both behind the repository and metrics; no new ones are added.

**Progress.** The extraction is one mechanical commit — move the private cards
to `lib/widgets/progress/` with no behaviour change — so upstream can review it
on its own. The hybrid Progress then lives in `lib/log/ui/progress/` and is
routed from `app_shell`; the shared file keeps only the sheets other screens
import. This is the single replacement; every other screen delegates.

**Check.** A change is inside the boundary when each shared-file hunk is an
import, a wiring line, a route entry, or a one-expression delegation. The plan
lists the files it expects to touch, and the PR records `git diff --stat` for
them; there is no numeric cap. New tests live under `test/log/`; shared tests
change only fixtures or call sites, as the running feature did.

**Rejected.** Editing shared screens in place (hybrid logic in upstream files);
leaving `progress_screen.dart` routed and untouched (its private cards force
duplication); deleting it (upstream cannot take the change); moving `StatsState`
or `FitState` wholesale (large divergence for no boundary gain); adding fields to
`LoggedSession` or replacing it with `Activity` (reopens invariant 3 and the blob
schema).

Recorded in `docs/plans/hybrid-athlete/spec.md` (Upstreamability),
`docs/adr/0004-upstream-boundary-is-delegation.md`, and the map.
