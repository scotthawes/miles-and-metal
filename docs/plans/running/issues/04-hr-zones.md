# 04 — Heart-rate zones (Karvonen) and settings

**Blocked by:** 01
**Size:** M

## Outcome

The app knows your zones, shows time in zone for every run, and the run types
have sensible default targets.

## Scope

- Settings: max HR (default 220 − age, editable), resting HR (Health Connect
  7-day average, fallback 60, editable), live preview of the five zone bounds.
- `zones.dart`: HR reserve model. Zone bounds at 50/60/70/80/90% HRR + resting;
  `zoneFor(bpm)`, `zoneTime(samples) -> [5]`.
- Persisted zone snapshot on each run, so changing max HR later does not rewrite
  history.
- Default bands per run type: base Z2, threshold Z4, VO2max Z5, anaerobic short
  Z5+, sprint maximal; each editable and reset-able.
- Ride uses the same HR bands; speed bands are display-only in v1.

## Out of scope

Lactate-threshold zones, HRV, readiness.

## Acceptance

- Max 190, resting 50 → bounds 120/134/148/162/176; a 148 bpm sample is Z3.
- Changing max HR changes future runs only; past zone time is unchanged.
- Missing resting HR falls back cleanly with a visible hint.
- Zone settings survive backup and restore.

## Tests

Unit: bound math including edge cases (max < resting, equal), zone time with
gaps, snapshot immutability. Widget: settings validation.

## Touch points

`lib/runs/analysis/zones.dart`, `lib/state/run_state.dart`,
settings screen, `l10n/*.arb`.

## Built

- **Settings.** `HrSettingsScreen` (Preferences → Training → Heart rate): max HR
  and resting HR with steppers and sane clamps, a five-zone preview showing each
  bound and its upper edge, and per-run-type bands as chips with `Default` and a
  `RESET`. The resting HR row reads Health Connect's 7-day average and shows
  `No Health Connect data · using 60` when there is none, which is the ticket's
  "visible hint"; tapping the value adopts it.
- **Storage.** `zoneBands` persists with the rest of the settings and travels in
  the backup (`applyBackup` needed the same read `loadFromStore` got — the
  backup test caught it). Band overrides equal to the default are not stored.
- **Per-run snapshot.** `RunController` is handed the `ZoneModel` and writes
  `zoneSec` onto the run as it saves, so changing max HR later leaves past runs
  alone; `bandFor` now takes `fit.zoneBands`, so an override changes what the
  live screen alerts on.

