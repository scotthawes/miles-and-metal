# Run list and detail — the first visible saved run

Ticket 07, plus the list it needs to be reachable at all. The device pass found
that a run saved correctly and was then invisible, because nothing read
`RunStore.list()`.

## What this slice builds

- **`lib/runs/analysis/route_simplify.dart`** — Douglas–Peucker over metre
  coordinates, endpoints kept. Ticket 07 asks for simplification at draw time;
  a 1 Hz track is far denser than a 200 px box needs.
- **`lib/runs/ui/run_list_screen.dart`** — route `runs`, reached from a
  **Runs** card at the top of the **Progress** tab (and from Settings →
  Training, less discoverably). Newest first, each row a sport icon, name or type, date,
  distance and moving time. An empty state that is not the gym history's
  "no workouts this month".
- **`lib/runs/ui/run_detail_screen.dart`** — route `run-detail`, keyed by
  `fit.activeRunId`. Stats (distance, moving time, pace, or speed for a ride),
  the route drawn with `CustomPainter` when there is one, the splits table with
  per-split pace, and manual laps. Edit name and type; delete with a 5 s undo.
  A treadmill run shows stats and splits and no empty route box. A missing or
  unreadable run reads as missing rather than crashing.
- **`RunSession.withName` / `withType`** — edits, with type changes leaving
  `zoneSec` untouched, which is ticket 07's acceptance point.

- **Progress shows runs, not just a link to them.** The card carries this
  week's distance and count (`runsThisWeek`, Monday-based, tested), so the
  Progress tab answers "how far did I run this week" without a tap. The rest of
  ticket 08 — per-type distance, longest run, sport split, and runs in
  History/Today — is not in this slice.

- **The day sheet lists runs.** Tapping a day on the heatmap (Home or
  Progress) or in History now shows that day's runs above the gym work, with
  distance and moving time, and tapping one opens the run detail. `runsOnDay`
  is a tested pure function, so the calendar-day rule (a 23:50 run belongs to
  that day) has one home.

## Also fixed

`RunRecorder.addManualDistance` stamped splits with the last 1 Hz tick, so two
+1.0 km taps inside one second produced two splits with the same `ms` and a
`0 s` duration. The stamp is now wall-clock and strictly increasing.

## Deliberately left out

HR chart and zone bars, elevation gain, the share sticker, and folding runs
into History/Today/Progress — the second half of 07's scope belongs with
ticket 08, where the aggregation rules live. This slice stops at "open the run
and see what happened".

## Tests

`run_route_simplify_test`: straight line to two points, corner preserved,
tolerance bracket, endpoint/order preservation.
`run_detail_test`: stats and splits with no route box, delete and undo, missing
run, list rows and empty state, corrupt file skipped by `list()`.
