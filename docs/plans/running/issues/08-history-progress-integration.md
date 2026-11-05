# 08 — History, timeline and progress integration

**Blocked by:** 07
**Size:** M

## Outcome

One training log: runs sit beside gym sessions, and progress reflects the week
you actually trained.

## Scope

- History and Timeline: runs appear as entries with sport icon, distance, time,
  type; a Runs filter; tap opens the detail screen.
- Today: a finished run shows in today's activity, with a "run again" action.
- Progress: distance per week and per type, zone-time bars, longest run, and a
  sport split. Volume charts stay gym-only.
- Stats rules: runs add to session count, streaks and weekly distance; they add
  nothing to volume, tonnage or sets.
- Calendar day attribution uses the run's start time, matching gym sessions.

## Out of scope

Combined load/TSS scores, best efforts, PBs per distance (v2 hook only).

## Acceptance

- A week with 3 runs and 3 gym sessions shows 6 sessions and the correct
  distance; tonnage is unchanged by the runs.
- A run at 23:50 counts on that calendar day.
- Deleting a run updates History, Today and Progress without a restart.
- Filter state survives navigating away and back.

## Tests

Unit: stats aggregation with mixed entries, streak edge cases. Widget: history
row, filter, progress cards with fixtures.

## Touch points

`lib/state/stats_state.dart`, `lib/screens/history_screen.dart`,
`lib/screens/timeline_screen.dart`, `lib/screens/progress_screen.dart`,
`lib/screens/home_screen.dart`.
