# 02 — GPS recorder, foreground service, auto-pause

**Blocked by:** 01
**Size:** L

## Outcome

Press start, put the phone in a pocket, run 10 km, press stop, and get a usable
track with distance, moving time and splits — with the screen locked.

## Scope

- `LocationSource` interface; Android implementation on the framework
  `LocationManager` (high accuracy, 1 Hz moving, 5 s stationary). No distance
  filter: it suppresses the stationary fixes that auto-pause and resume need,
  and `minTime` already throttles.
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

- Auto-pause is a switch on the start sheet (off by default), passed straight to
  the recorder; the policy itself was already built and tested.
- Neither the bridge nor the service has been compiled or run on a device; the
  empty `ndk/28.2.13676358` and uncached AGP artefacts block any Android build
  on this machine.

## Two first-run crashes, found by reading before any device run

Neither could be caught by the Dart suite, and both would have killed the very
first run on a phone:

- **No channel before `startForeground`.** The channel was created in `render`,
  which ran *after* `startForeground` (`startForeground(ID, notification())`,
  then `render`). On a fresh install the channel does not exist yet, so the
  service notification is posted to a missing channel and Android throws
  `Bad notification for startForeground: invalid channel for service
  notification`. The channel is now created in `enterForeground` before the
  promotion.
- **The foreground service was started while the permission dialog was open.**
  `RunScreen.initState` starts the recorder (whose `AndroidLocation.start()`
  opens the permission dialog and does not return until it is answered) and
  then calls `RunService.start` immediately. A `location`-type foreground
  service is refused at promotion without a location permission — Android 14
  throws `SecurityException` — so the first run crashed before the user could
  say yes.

The rule now: `start` asks for the foreground only when the permission is
already granted, and otherwise starts a plain service with the same
notification. Promotion is retried on every `update`, and the run screen
updates once a second, so the service becomes a real `location` foreground
service within a second of the grant. Nothing is a silent fallback: the
notification is identical either way and the promotion is retried, not dropped.

Known consequence: a treadmill run with the location permission denied stays a
plain started service, so Android may stop it once the app is in the background.
Asking for location up front on the start sheet (ticket 11) removes the case.


## Touch points

New `lib/runs/recorder/`, `android/app/src/main/kotlin/.../RunService.kt`,
`AndroidManifest.xml` (service + permissions), `pubspec.yaml`.

## First compile, 2026-11-06

`./gradlew :app:compileDebugKotlin` after installing the NDK, once the
dependency downloads finished (27 min for the first pass, plugin modules
included). It failed on exactly one line, and on none of the code above:

```
e: RunService.kt:70:20 Assignment type mismatch: actual type is
   'Map<Any, Any>', but 'Map<Any?, Any?>' was expected.
```

`stop()` cleared the notification arguments with `emptyMap<Any, Any>()`. `Map`'s
key type is invariant in Kotlin, so `Map<Any, Any>` is not a `Map<Any?, Any?>`
and the assignment never compiled. Fixed to `emptyMap<Any?, Any?>()`.

The lesson is worth keeping: three of these files had never been through a
compiler, and the only error in 2,700 lines of Kotlin was a type argument on a
cache-clearing line — the kind of thing a reader skims and a compiler catches
in a second. **Nothing in `android/` is "written" until `compileDebugKotlin`
has passed.**

## Packaging, same day

`:app:assembleDebug` succeeded and produced `build/app/outputs/flutter-apk/app-debug.apk`
(184 MB debug — unbundled, so expect ~30 MB per ABI in a split release build).
What that verifies that the Kotlin compile does not:

- the service declaration merges as intended — `com.gymmane.app.RunService`,
  `android:exported="false"`, `android:foregroundServiceType="location"`;
- `FOREGROUND_SERVICE_LOCATION` reaches the final manifest;
- the notification icon `R.drawable.ic_stat_gymmane` links in every density.

One thing that looked like a spec breach and is not: the **debug** manifest carries
`android.permission.INTERNET`. It is Flutter's own `android/app/src/debug/AndroidManifest.xml`
(the Dart VM service needs it), it is merged only into debug, and
`:app:processReleaseMainManifest` leaves zero occurrences of `INTERNET` and zero of
`ACCESS_NETWORK_STATE` in the release manifest. Check the release merge, not the debug
APK, before claiming the no-network invariant.

## Review fixes (2026-11-06)

Two recorder rules the tests could not see, because every fixture supplied a
platform speed and every pause fixture resumed before asserting:

- **An open pause counted as moving time.** `movingSec` subtracted only pauses
  that had already been closed, so stopping the run while paused saved
  `movingSec == elapsedSec` and an average pace that included the standing
  still.
- **Auto-pause paused a moving runner whose phone reported no speed.** The
  recorder passed `fix.speedMps ?? 0` to the policy, which read "no speed" as
  "standing still" — while `distance.dart` already treats a missing speed as
  "judge by distance". A GPS fix without speed now means *unknown*, and unknown
  proves nothing: it neither starts the below-threshold timer nor keeps the run
  paused. `AutoPause.update` takes a nullable speed and says so.

Both have regression tests: stopping while paused saves zero moving seconds,
and eight fixes without a speed leave an auto-pause run running with its
distance intact.
