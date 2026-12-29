# 09 — GPX export, FIT share, Health Connect write-back

**Blocked by:** 01
**Size:** S–M

## Outcome

A run can leave the app: as a GPX route, as a FIT activity, and as a Health
Connect session other apps can see.

## Scope

- GPX 1.1 export from `RunSession.route` (+ HR extension optional), via the
  existing share sheet; `share_plus` already present.
- FIT activity export reusing `fit_export.dart` patterns, including distance,
  duration and HR where available; keep the existing gym FIT share untouched.
- Health Connect write-back: extend `HealthBridge.kt` to attach a
  `DistanceRecord` and duration for run sessions; store `hcRecordId` so a delete
  or edit can update rather than duplicate.
- Never write a run that was itself imported/backfilled from HC (guard on
  `source`/`hcRecordId`).

## Status (2026-11-09)

GPX share is in: `lib/runs/export/`, plan `docs/plans/running/run-export.md`.
Health Connect write-back is in: `writeRun` writes the session and its distance,
the run keeps the client id, delete removes both, and write-back is skipped for a
run already written or migrated (`docs/plans/running/hc-runs.md`). It needs a
device pass with Health Connect installed. FIT share remains open: it needs a run
message set (record, lap, session, event) and a validator or device to trust the
binary.

## Out of scope

TCX, Strava upload, GPX import, route following.

## Acceptance

- An exported GPX opens in a route viewer with the correct start and end.
- FIT share produces a file the existing consumer accepts.
- HC shows the run with distance and duration; re-saving after an edit does not
  create a second session.
- No HC write when the run came from HC.
- Airplane mode: all three paths still work (no network).

## Tests

Unit: GPX XML with special characters in the name; distance aggregation; HC
guard conditions. Manual: one real export opened elsewhere.

## Touch points

`lib/runs/export/`, `android/.../HealthBridge.kt`, `lib/services/fit_export.dart`
(extract shared bits, no behaviour change for gym).
