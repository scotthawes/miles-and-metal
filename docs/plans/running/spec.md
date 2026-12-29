# Running and riding in GymMane — spec

Status: agreed 2026-11-05. Fork of `InlitX/GymMane` at `7579501`, branch `feat/running`.

## Goal

Make the fork the only fitness app a runner needs: record runs and rides with GPS
and heart rate, log them beside gym sessions, and review them without any account,
server or network permission.

## Non-goals (v1)

Live map, watch recording, walk/hike as activities, sleep-derived readiness,
route matching, segments, personal heatmap, always-on screen, social anything.

## Invariants

1. **No network.** No `INTERNET` permission, no analytics, no remote data. GPS and
   BLE need neither. `ACCESS_NETWORK_STATE` stays removed.
2. **GPLv3 + §7(b).** `ADDITIONAL_TERMS.md` attribution stays in the About screen.
3. **The gym store is untouched.** Runs do not go into the `gymmane_v1`
   SharedPreferences blob. `LoggedSession` does not change.
4. **Upstreamable shape.** New code lives in `lib/runs/` behind `RunState`, with
   minimal edits to shared files (`fit_state.dart`, `app_shell.dart`, `stats_state.dart`).
5. **Offline and local.** All data in app documents, covered by the existing zip backup.

## Decisions

| Area | Decision |
|---|---|
| Model | `RunSession` entity, one JSON file per run |
| Storage | `documents/runs/<id>.json` + rebuildable `index.json` |
| Activities | run, ride. Treadmill is `run` with `source: manual` |
| Run types | base, threshold, VO2max, anaerobic, sprint, free |
| GPS | adaptive: 1 Hz moving (>0.5 m/s), 5 s stationary, high accuracy |
| Start | wait for first fix, visible "waiting for GPS" state |
| Route | stored, drawn after the run with `CustomPainter`, no tiles |
| HR live | optional BLE strap (GATT Heart Rate service) |
| HR backfill | Health Connect, when no strap was worn |
| Zones | Karvonen (HR reserve), 5 zones, user-set max HR, resting HR from HC |
| Type bands | each type owns editable default HR band and pace band (ride: speed) |
| Splits | auto per km/mi + manual lap button |
| Cues | TTS: split, avg pace, HR/zone; start/pause/resume/stop; band breach |
| Intervals | in-app builder, saved templates, executed by the cue engine |
| Auto-pause | off by default, toggle per run |
| Tracking UI | foreground service + ongoing notification (pause, lap, stop) |
| History | runs in History/Timeline with a Runs filter |
| Stats | sessions, streaks and distance count; volume/tonnage does not |
| Export | GPX, FIT share, Health Connect write-back with distance and duration |
| Sleep | last-night card on Today + row in Progress, from `READ_SLEEP` |
| Units | distance unit decoupled from the kg/lb setting, default from locale |
| Watch | not in v1 |

## Data model

`RunSession` (schema `v: 1`):

```jsonc
{
  "v": 1,
  "id": "20261105T071203Z-3f2a",
  "start": "2026-11-05T07:12:03Z",
  "end":   "2026-11-05T08:01:44Z",
  "sport": "run",              // run | ride
  "type":  "base",             // base|threshold|vo2max|anaerobic|sprint|free
  "name":  "Morning base",
  "elapsedSec": 2981,
  "movingSec": 2870,
  "distanceM": 8420.5,
  "avgHr": 148, "maxHr": 171,
  "kcal": 612,
  "source": "gps",             // gps | manual (treadmill)
  "route": [[lat, lon, eleM, ms], ...],
  "hr":    [[ms, bpm], ...],
  "splits": [{ "ms": 0, "distM": 1000, "durSec": 286 }, ...],
  "laps":   [{ "ms": 0, "distM": 1000, "kind": "auto" | "manual" }, ...],
  "interval": { "templateId": "...", "steps": [...] } | null,
  "zoneSec": [312, 1400, 900, 200, 58],
  "note": "",
  "hcRecordId": null,
  "migratedFrom": null
}
```

Rules:

- **Write atomically**: temp file then rename. A failed write must not lose a
  previous run.
- **Index** (`runs/index.json`) holds summary fields for list screens; if it is
  missing or fails to parse, rebuild it by scanning the directory.
- **Route size**: raw 1 Hz points kept. Simplification happens at draw time,
  never at write time, so exports and future matching keep full fidelity.
- **Migration** (idempotent, guarded by `runsMigratedV1`): each logged
  `outdoor-run` / `outdoor-cycling` exercise becomes a `RunSession` with
  `source: manual`, distance/time taken from its sets, `migratedFrom` set to the
  session date. If the gym session has no exercises left, it is removed.

## Components and seams

```
lib/runs/
  model/run_session.dart        pure data + JSON
  store/run_store.dart          atomic files, index, backup integration
  recorder/location_source.dart      interface; GpsLocationSource; FakeLocationSource
  recorder/hr_source.dart            interface; BleHrSource; HealthConnectHrSource
  recorder/run_recorder.dart         state machine: idle→waiting→running→paused→stopped
  recorder/auto_pause.dart           pure policy (speed < 0.5 m/s for 5 s)
  analysis/zones.dart                Karvonen math, zone time
  analysis/splits.dart               split + lap builder from points
  analysis/route_simplify.dart       Douglas–Peucker
  analysis/best_efforts.dart         (v2 hook, not in v1)
  cues/cue_engine.dart               rules + VoiceCoach adapter
  intervals/interval_model.dart      templates and steps
  ui/…                               start sheet, live screen, detail, settings
  run_state.dart                     mixin on FitCore, `fit` exposes it

lib/log/
  activity_entry.dart                sealed entry: strength (LoggedSession) | cardio (RunSummary)
  training_log.dart                  the seam: day/month queries, kind, day key
```

The app has one training log. `TrainingLog` answers what happened on a day or
in a month, over two adapters: gym sessions from `fit.sessions` and run
summaries from `RunStore`. It is read-only; writes stay with `FitState` and
`RunStore`. Runs count as sessions, duration and distance, never as sets or
tonnage. See `docs/adr/0001-two-stores-one-seam.md` and `GLOSSARY.md`.

`LocationSource` and `HrSource` are interfaces so every test runs without
hardware. `RunRecorder` is pure Dart with an injectable clock, so the state
machine and auto-pause are unit-testable.

## UX

**Start.** Type picker (or template), target band shown, "waiting for GPS" until
first fix, then Start. Treadmill: distance/time target instead of GPS.

**During.** Live pace/speed, distance, elapsed, HR and zone, current split.
Lap button, pause/resume, stop with hold-to-confirm. Notification mirrors these.
Screen may lock; audio cues continue.

**Cues.** On split: split time, average pace, HR and zone. On state change:
start, pause, auto-pause, resume, stop. On breach: paced/zone alert after 20 s
outside the band, with a 60 s cooldown. Interval steps announce transitions and
count down the last 3 seconds.

**After.** Summary → save. Run detail: route, splits table, HR/zone chart, type
and name editable, export and share, delete.

**Settings.** Max HR (220−age default), resting HR (HC average, fallback 60),
zone preview, per-type default bands, unit override, auto-pause default, cue verbosity.

## Testing

- Unit: zone math, split/lap builder, auto-pause policy, route simplification,
  cue rules, interval state machine, migration idempotency.
- Fake sources: a scripted `LocationSource`/`HrSource` drives recorder tests,
  including GPS gaps, bad accuracy, and a stop/start.
- Widget: start sheet, live screen with fake streams, run detail with a fixed route.
- No golden tests for the route painter until the detail screen settles.
- `flutter analyze` and `flutter test` stay green; CI unchanged.

## Risks

- **Foreground service + background location** is the most policy-sensitive
  piece; the notification must be the only always-visible surface.
- **BLE reliability** varies by strap; reconnection and "no strap" fallback must
  be explicit states, never a silent failure.
- **Battery** is the top user complaint for every run tracker. Adaptive sampling
  and no live map are the mitigations; measure before adding anything.
- **Upstream drift**: keep edits to shared files small and additive so a rebase
  stays possible.
- **Storage growth**: an hour at 1 Hz is ~3,600 points (~150 KB). Fine per run;
  the index keeps list screens from loading them.

## Tickets

See `issues/` and the graph in `README.md`.
