# 02 — GPS recorder, foreground service, auto-pause

**Blocked by:** 01
**Size:** L

## Outcome

Press start, put the phone in a pocket, run 10 km, press stop, and get a usable
track with distance, moving time and splits — with the screen locked.

## Scope

- `LocationSource` interface; Android implementation via `geolocator`
  (high accuracy, 1 Hz moving, 5 s stationary, distance filter 3 m).
- Foreground service of type `location`; ongoing notification with elapsed
  time, distance, pace and pause/resume/stop actions.
- `RunRecorder` state machine: `idle → waitingForFix → running ⇄ paused → stopped`.
- Distance from haversine with a 3 m jitter gate; elevation smoothed; GPS gaps
  recorded as gaps, never as straight-line distance.
- Splits and laps built on the fly and persisted on stop.
- Auto-pause policy as a pure function (speed < 0.5 m/s for 5 s), off by default.
- Recover an in-progress run after process death (journal the last checkpoint
  every 30 s, offer to resume or save).

## Out of scope

UI beyond the notification, HR, zones, cues.

## Acceptance

- A 30-minute treadmill-free walk test produces a sane distance (±3% vs known).
- Locking the screen does not interrupt recording.
- Pausing stops distance accumulation and splits; resuming continues them.
- Auto-pause on: standing still for 5 s pauses; moving resumes.
- Process kill during a run offers recovery and loses at most 30 s.
- Airplane mode does not affect recording.

## Tests

Unit with `FakeLocationSource`: jitter rejection, GPS gap, pause/resume,
auto-pause hysteresis, checkpoint recovery. No hardware in CI.

## Known issues

- **Slow movement was swallowed by the gate.** The original 3 m gate moved the
  anchor on every rejected fix, so a runner covering less than 3 m between fixes
  (below 3 m/s at 1 Hz) recorded zero. Fixed: the accumulator now ignores fixes
  whose `accuracyM` exceeds 30 m, absorbs fixes below 0.5 m/s, and — when the
  platform reports speed — counts every step above 0.5 m regardless of length.
  Without a speed, the anchor is held until 3 m accumulates, so slow movement
  still counts. Regression tests at 2.5 m/s, with and without speed.

## Route recording

Found in review: the recorder never wrote a route, so a saved run had distance
but no track — the spec's `"route": [[lat, lon, eleM, ms], …]`, and this
ticket's "GPS gaps recorded as gaps", were both unmet. The fakes hid it because
they only feed fixes and no test asserted points.

The rule now:

- every fix the recorder trusts becomes a point (`lat`, `lon`, `eleM`, `ms`);
  a fix whose accuracy is worse than the accumulator's limit is not trusted;
- fixes arriving while paused are not points, so a pause is a gap;
- nothing is interpolated, so a dropped GPS segment stays a gap rather than a
  straight line;
- the checkpoint carries the track, so a resumed run keeps the points it had.

Simplification stays at draw time (Douglas–Peucker), as the spec says.

## Foreground service

Built as `RunService.kt`, a `location`-type foreground service that holds an
ongoing notification with distance · elapsed, pause/resume and stop actions.
The actions travel back to Dart on `gymmane/run`; the run screen starts the
service with already-localised labels, refreshes it every second, and stops it
when the run saves or the screen is left.

## Still open here

- The GPS interval is fixed at 1 Hz; the spec asks for 1 Hz while moving and
  5 s while stationary.
- Auto-pause is a switch on the start sheet (off by default), passed straight to
  the recorder; the policy itself was already built and tested.

- Neither the bridge nor the service has been compiled or run on a device; the
  empty `ndk/28.2.13676358` and uncached AGP artefacts block any Android build
  on this machine.


## Touch points

New `lib/runs/recorder/`, `android/app/src/main/kotlin/.../RunService.kt`,
`AndroidManifest.xml` (service + permissions), `pubspec.yaml`.
