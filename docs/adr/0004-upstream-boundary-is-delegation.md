# ADR 0004 — The upstream boundary is delegation-only

Status: accepted 2026-11-07
Context: the hybrid-athlete spec, the running spec's invariant 4, and wayfinder
ticket "Upstream boundary and the shared-file edit budget".

## Decision

Hybrid logic lives in `lib/log/`. A shared file may gain an import, a wiring
line, a route entry or a one-expression delegation — never a kind switch, an
aggregation, a formatter or new state. If a shared file needs more, the code
moves to `lib/log/` and the file calls it.

`models/workout.dart` (`LoggedSession` and the `gymmane_v1` blob schema),
`runs/model/run_session.dart` and both on-disk formats are frozen. `lib/runs/**`
is otherwise fork-local and may change freely.

`FitState` and `RunStore` remain the storage adapters. The repository calls
them, persists first, then notifies once; write call sites move to the
repository one call at a time. Neither store learns about the other kind.

Progress is the single replacement. Its private cards move to
`lib/widgets/progress/` in one mechanical commit with no behaviour change; the
hybrid screen lives in `lib/log/ui/progress/` and is routed from `app_shell`;
`progress_screen.dart` keeps only the sheets other screens import
(`showDaySheet`, `showBodyweightSheet`).

The boundary is checked by review, not a line cap: each shared-file hunk is an
import, a wiring line, a route entry or a one-expression delegation, and the PR
records `git diff --stat` for those files. New tests live under `test/log/`.

## Why

The fork must stay upstreamable (running spec invariant 4). The running feature
proved the shape: all new capability in `lib/runs/`, with surgical shared-file
diffs (`fit_state` +68 lines, `stats_state` +40, `history` +25, `app_shell`
+20). Hybrid conditionals written in place would multiply that across every
summary surface and make an upstream review impossible — a reviewer cannot tell
a genuine bug fix from a fork-only branch of logic inside `stats_state`.

Delegation keeps each shared-file change reviewable and rebaseable on its own.
Replacing every screen would be safer for rebases but would fork the whole app,
which is the opposite of the goal. Progress is the one screen whose composition
changes rather than its data source — a filter, a filter-dependent hero, and
kind blocks — and its cards are private classes, so a new screen cannot reuse
them. A mechanical extraction resolves both: upstream can take the refactor on
its own, and the hybrid screen composes the same cards without duplication.

Freezing the model and the formats is what keeps migration a move between
in-memory models and rollback cheap (ADR 0002). Adding shared fields to
`LoggedSession` or replacing it with `Activity` would reopen invariant 3 and put
the gym blob on a schema path.

## Consequences

- Every shared-file change is reviewable in isolation and rebases cleanly.
- Progress costs one mechanical extraction commit before the hybrid screen; the
  old screen class stays unrouted, and its sheets stay shared by Home, History
  and Nutrition.
- Two hybrid rules are inline today — `_activityDays` in `stats_state` and the
  `TrainingLog` construction in `fit_state`. They are the only exceptions and
  move behind the repository and metrics in stage 1.
- Without a numeric cap the rule is a judgement call; the auditable part is the
  per-hunk classification and the reported diff stat, not a line count.
- A later hybrid surface means adding to `lib/log/`, not editing a shared screen.

## Alternatives considered

- **Edit shared screens in place.** Smallest file count and reuses every widget,
  but puts hybrid conditionals in upstream files and produces one large diff
  no upstream reviewer can separate.
- **Freeze every shared file and replace every screen.** Maximum rebase safety,
  but the fork becomes a parallel app and upstream cannot take the change.
- **New Progress screen with the old file untouched.** Smallest shared diff, but
  the private cards force duplication, or leave the strength story unreachable
  from the new screen.
- **Delete the old Progress.** Cleanest fork, worst upstreamability.
- **Move `StatsState` or `FitState` wholesale into `lib/log/`.** Clean
  ownership, but a large divergence for no boundary gain, and every consumer
  changes import.
- **Add fields to `LoggedSession`.** One model, but reopens invariant 3 and the
  blob schema.
