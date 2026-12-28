# Run export: GPX share, with FIT and Health Connect deferred

Ticket: `docs/plans/running/issues/09-export-healthconnect.md` · spec:
`docs/plans/running/spec.md` ("Export | GPX, FIT share, Health Connect
write-back with distance and duration").

## Why

A recorded run stays inside the app. The ticket asks for a way to take it
elsewhere. GPX is the common denominator every other tool reads, and it needs
nothing but the route the app already stores.

## What changes

- **`lib/runs/export/gpx.dart`** — `runGpx(run)`: a GPX 1.1 track with one
  `trkpt` per stored point, its elevation when the point has one, and its time.
  The track type is running or cycling; the name is XML-escaped. When the run
  has heart-rate samples, each point also carries the Garmin TrackPointExtension
  heart rate from the latest sample at or before it, but only within 10 s —
  the same gap the HR chart breaks its line on — so a strap dropout exports as
  no HR rather than a stale beat. The `gpxtpx` namespace is declared only then.
- **`lib/runs/export/run_export.dart`** — writes the file to the temporary
  directory and opens the system share sheet as `application/gpx+xml`.
- **`lib/runs/ui/run_detail_screen.dart`** — a share action on a run with a
  route; a failure shows the existing share-failed toast.

## Decisions

- **GPX first, because it is verifiable here.** The format is text and the tests
  assert it directly. A run FIT is a binary message set (record, lap, session,
  event) that needs a real parser or device to trust; the strength FIT writer
  exists but has no run messages, and shipping a guessed binary is worse than
  shipping none. FIT stays open on the ticket with that reason.
- **Health Connect write-back is its own slice.** It needs the platform channel,
  the exercise permission, and a device pass; it is not a share-sheet call.
- **Fewer than two points means no route, so no export.** A treadmill run has
  no track to share; the action and the route box use the same gate.
- **The name is escaped, and the file name is sanitised.** A run called
  `A & B` must not break the XML, and `5k / 10k` must not become a path. Letters,
  digits, spaces and `._-` survive; the rest is dropped and the stem is capped.
  An unnamed run exports as `GymMane`.
- **Coordinates are fixed decimal.** `double.toString()` emits exponent form for
  values below 1e-6, which GPX's `xsd:decimal` forbids; points are written with
  seven decimals.

## Tests

- `test/run_gpx_test.dart`: the declaration, one point per route point, lat/lon,
  elevation present and absent, times, the type for a run and a ride, escaping,
  the unnamed fallback, a sub-1e-6 coordinate, and the shared file name.
- Full `flutter test` and `flutter analyze`.

## Left open on ticket 09

- FIT share for a run (needs a run message set and a validator).
- Health Connect write-back with distance and duration (platform + permission +
  device pass).
