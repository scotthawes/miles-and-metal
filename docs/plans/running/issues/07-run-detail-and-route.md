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
