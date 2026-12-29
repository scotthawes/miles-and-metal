# Run detail: heart rate, zones, climb and per-split effort

Spec: `docs/plans/running/spec.md` ("After. … Run detail: route, splits table,
HR/zone chart, …" and "Zone math") · ticket
`docs/plans/running/issues/07-run-detail-and-route.md`.

## Why

Run detail shows the stats, the route, the splits and the laps. It does not show
the heart rate it recorded or the zones it spent time in, the split table keeps
no HR even though the ticket asks for it, and the route's elevation is stored on
every point but never read. The data and the zone model already exist; only the
surface is missing.

## What changes

- **`lib/runs/analysis/elevation.dart`** — `elevationGainM(route)`: the climb
  counted with a 3 m anchor. A rise counts only once it clears the anchor by
  3 m; a fall only re-anchors after 3 m. Vertical GPS noise at 1 Hz therefore
  does not accumulate into phantom metres. Returns null below two elevation
  samples, so "no elevation" and "flat" are different answers.
- **`lib/runs/analysis/zones.dart`** — `zoneTimeOf(run, model)` applies the
  stored-then-samples rule outside the widget; `averageHrIn(samples, startMs,
  durSec)` averages the samples that fall inside one split.
- **`lib/runs/ui/run_hr_chart.dart`** — `RunHrChart` and `RunZoneBars`.
  - The chart plots the HR samples on a domain fitted to the samples, not the
    whole zone range, so a 130–150 run is readable. It draws five zone bands
    from the current `ZoneModel`, labels the low and high bpm and the elapsed
    span, and breaks the line across a pause longer than the 10 s the zone math
    already ignores.
  - It carries a `Semantics` label and repaints on colour, model or language
    change.
  - The bars show the recorded `zoneSec` (or the samples' zone time when none
    was stored), clamped to five non-negative values.
- **`lib/runs/ui/run_detail_screen.dart`** — the stats card gains an HR line
  (average and max when recorded) and an elevation line (when the route has
  elevation). Each split row carries its average HR when samples cover it. The
  HR chart follows the laps; the zone bars follow the chart and require HR
  samples.
- **`lib/l10n/app_*.arb` and generated strings** — one new key, `runM` (`m`), so
  the elevation value carries its SI symbol like `runKm` does. The symbol is
  identical in every locale; unlike `km`, it is not localised.

## Decisions

- **Stored zone time wins for the bars.** `RunSession.zoneSec` is what the
  recorder measured with the model in force then; recomputing it against a later
  max HR would rewrite history. The samples are the fallback only when nothing
  was stored.
- **The bands are today's model.** The run does not persist its zone bounds, so
  a later max-HR change moves the shaded bands while the bars keep the recorded
  seconds. Persisting the model is a format change and out of scope; the screen
  shows what is true of each.
- **Climb is anchored, not summed.** A raw sum of 1 Hz GPS elevation gains
  hundreds of phantom metres on a stationary run. The 3 m anchor is the
  smallest processing that keeps the number honest.
- **No second chart with mixed units.** The chart's y axis is bpm only;
  elevation is a number in the stats.
- **The share sticker is a separate slice.** It needs a layout decision and a
  prototype, not a chart inside the detail screen.

## Tests

- `test/run_elevation_test.dart`: anchored climbs, a missing elevation as a gap,
  a descent-only route, vertical noise, and null below two samples.
- `test/run_zones_test.dart`: stored zone time wins; samples fill in when none
  was stored; a split averages only the samples inside it.
- `test/run_detail_test.dart`: a run with HR samples and stored zones shows the
  chart, the five zone labels, the average/max line, the climb and the per-split
  HR; a run without HR shows none of the heart-rate sections; a run with samples
  but no stored zones still draws the bars.
- Full `flutter test` and `flutter analyze`.
