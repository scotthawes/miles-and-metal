# 07 — Run detail, route drawing and edits

**Blocked by:** 01, 04
**Size:** M

## Outcome

Open a saved run and see what happened: the shape on the ground, the splits,
the heart rate, and the ability to fix the name or type.

## Scope

- Detail screen: route via `CustomPainter` with Douglas–Peucker simplification at
  draw time, start/end markers, no tiles, no network.
- Stats header: distance, moving time, average pace/speed, elevation gain.
- Splits table with per-split pace and HR; manual laps distinguished.
- HR chart with zone bands shaded; time-in-zone bars.
- Edit name and type; delete with undo; share sticker reuse from gym sessions.
- Handle degenerate cases: no route (treadmill), single point, corrupt file
  (show a readable error, never crash the list).

## Out of scope

Maps, segments, matched activities, best efforts.

## Acceptance

- A 10 km route renders in under 100 ms on a mid-range device after
  simplification.
- Treadmill runs show stats and no empty route box.
- A corrupt run file does not break the history list.
- Editing type does not change stored zone time.
- Delete is undoable for 5 s.

## Tests

Unit: simplification tolerance and endpoint preservation. Widget: detail with a
fixed route and HR fixture; corrupt-file state.

## Touch points

`lib/runs/ui/run_detail.dart`, `lib/runs/analysis/route_simplify.dart`,
`l10n/*.arb`.

## Built

Driven by the first device run: a saved run existed and no screen could show
it, because nothing called `RunStore.list()`.

- **`route_simplify.dart`** — Douglas–Peucker on a local metre projection,
  endpoints always kept. Five unit tests: a straight line collapses to two
  points, a corner survives, tolerance brackets small and large wobbles, short
  routes are returned untouched, kept points are originals in order.
- **Runs list** (`lib/runs/ui/run_list_screen.dart`) — route `runs`, reached
  from Settings → Runs. Newest first; sport icon, name or type, date, distance,
  moving time. It has its own empty state rather than the gym history's
  "no workouts this month".
- **Detail** (`lib/runs/ui/run_detail_screen.dart`) — route `run-detail`, keyed
  by `fit.activeRunId`. Stats, the route as a `CustomPainter` polyline when
  there is one, splits with per-split pace, manual laps. Name and type are
  editable; a type edit leaves `zoneSec` untouched (acceptance point). Delete
  offers a 5 s undo. A treadmill run shows stats and splits with **no empty
  route box**, and a missing or unreadable run reads as missing instead of
  crashing.
- **Manual split stamps** — `addManualDistance` used the last 1 Hz tick, so two
  +1.0 km taps inside a second produced two splits with the same `ms` and a
  `0 s` duration. It now uses a strictly increasing wall clock.

Not built: the HR chart with zone bands, time-in-zone bars, elevation gain, the
share sticker, and the "10 km in under 100 ms" measurement (no 10 km fixture on
hardware yet). Folding runs into History/Today/Progress remains ticket 08.
