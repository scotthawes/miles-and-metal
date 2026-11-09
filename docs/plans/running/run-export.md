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
  The track type is running or cycling; the name is XML-escaped.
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
- **No route means no export.** A treadmill run has no track to share, so the
  action is hidden rather than producing an empty file.
- **The name is escaped.** A run called `A & B` must not break the XML.

## Tests

- `test/run_gpx_test.dart`: the declaration, one point per route point, lat/lon,
  elevation present and absent, times, the type for a run and a ride, and
  escaping.
- Full `flutter test` and `flutter analyze`.

## Left open on ticket 09

- FIT share for a run (needs a run message set and a validator).
- Health Connect write-back with distance and duration (platform + permission +
  device pass).
