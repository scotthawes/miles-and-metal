# Soleus — user stories

Evidence-based stories derived from the shipped code, the README and the
tracker (`scotthawes/miles-and-metal`). Every story is tagged:

- **shipped** — implemented and covered by tests and/or a working code path
- **partial** — implemented in code, but a device pass or a slice is outstanding
- **missing** — no code path exists today

Line references are to the tree at the time of writing; tracker numbers refer
to GitHub issues in this repo.

## Personas

Each persona exists only where a concrete feature path in the code serves it.

| Persona | Justification (code path) | Primary journey |
|---|---|---|
| Recreational runner | GPS recorder + live screen + run detail (`lib/runs/recorder/`, `lib/runs/ui/run_screen.dart`, `run_detail_screen.dart`) | Record → review → export |
| Hybrid strength + running athlete | Programmes with gym/running/hybrid families, Today schedule, adaptive progression (`lib/runs/programmes/`, `lib/state/progression_state.dart`) | Plan → train → adapt |
| Sleep-aware trainer | Health Connect sleep read, last-night card and Progress sleep row (`lib/services/health_metrics.dart`, `lib/widgets/sleep_card.dart`, `lib/log/ui/progress/progress_page.dart`) | Wake → check sleep → decide session |
| Data-sovereign self-hoster | No accounts/ads/analytics and no `INTERNET` permission (README; `android/app/src/main/AndroidManifest.xml`); CSV/ZIP backup, F-Droid reproducible build (`.github/workflows/build-apk.yml`) | Own → back up → restore anywhere |
| Plan sharer (coach-ish) | Programme pack export/import, plan-share JSON/CSV import incl. AI-pasted plans (`lib/runs/programmes/programme_import.dart`, `lib/services/plan_share.dart`) | Share → import → follow |
| Progress photographer | Progress shots by pose, body measurements, exercise media (`lib/models/progress_shot.dart`, `lib/state/measures_state.dart`, `lib/services/media_store.dart`) | Record → compare over time |

## Journey 1 — Record a session

### Runner

- **US-R1 (partial-device).** As a recreational runner, I want to start a GPS run with
  sport and type and see live elapsed, moving time, distance, current/average
  pace (speed on rides), splits and laps, so I can follow a session without
  unlocking the phone — acceptance: live screen works from checkpointed
  recorder state (`RunRecorder`, `run_screen.dart`); treadmill/manual mode
  adds distance by hand and saves with no route.
- **US-R2 (partial).** As a runner, I want auto-pause, voice cues for splits
  and band breaches, and the run to survive process death, so recording is
  trustworthy pocketed — acceptance: cue debounce rules tested
  (`lib/runs/cues/`), checkpoint resume tested incl. auto-pause restore;
  *device acceptance outstanding* on a real run with screen locked (#3, #6).
- **US-R3 (partial).** As a runner with a BLE strap, I want live heart rate,
  zone and reconnect cues, and HC backfill when no strap is worn, so effort is
  visible without guesswork — acceptance: `HrLink` state machine and HC
  fallback tested (`lib/runs/recorder/hr_source.dart`); *real-strap pass
  outstanding* (#4).
- **US-R4 (shipped).** As a strength athlete, I want set logging with rest
  timer, RPE/RIR, warm-up/drop/failure sets and supersets, so a gym session is
  captured in seconds — acceptance: session flow + rest alarm
  (`lib/services/rest_alarm.dart`) covered by the test suite.

### Sleep-aware trainer

- **US-S1 (partial).** As a trainer, I want last night's sleep (duration,
  bedtime→wake) on Today and 7/30-day averages in Progress, hidden when no
  data or permission is revoked, so I can decide to move a hard session —
  acceptance: wake-day attribution, nap filtering, prune-on-revoke and DST
  attribution tested (`lib/services/health_metrics.dart:190-201`,
  `test/sleep_by_day_test.dart`); *device pass against real Health Connect
  data outstanding* (#11).
- **US-S2 (shipped).** As a user, I want sleep/energy self-ratings per session
  to correlate with performance, so readiness inputs improve — acceptance:
  rating persistence + readiness effect covered (`lib/state/stats_state.dart`,
  `test/readiness_test.dart`).

## Journey 2 — Review progress

- **US-V1 (shipped).** As a runner, I want run detail with route drawing,
  splits (with per-split HR), HR chart with zone bands, time-in-zone bars and
  elevation gain, so I can see what happened — acceptance:
  `run_detail_screen.dart`, `run_hr_chart.dart`, `elevation.dart`; treadmill
  runs show no empty route box; corrupt files read as missing (#8).
- **US-V2 (shipped).** As a hybrid athlete, I want runs beside gym sessions in
  History/Timeline/Today/Progress with correct session counts, streaks and
  weekly distance and no tonnage pollution — acceptance:
  `TrainingLog` integration tested (`test/training_log_stats_test.dart`).
- **US-V3 (shipped).** As a progress photographer, I want front/side/back
  progress shots per date and body measurements with due reminders, so change
  over time is visible — acceptance: shots round-trip through backup
  (`lib/models/progress_shot.dart`, tolerant parsing), measures due math
  (`lib/state/measures_state.dart`).
- **US-V4 (partial).** As a runner, I want a 10 km route to render quickly
  (<100 ms after simplification) — acceptance: Douglas–Peucker at draw time
  shipped (`lib/runs/analysis/route_simplify.dart`); *the timing measurement
  on hardware is outstanding* (#8).

## Journey 3 — Plan and follow a programme

- **US-P1 (partial-UX-hidden, fixed by #76 pending merge).** As a hybrid athlete, I want to pick a gym, running or
  hybrid programme family, tailor it from my history, preview phases and
  start it, so structure replaces guesswork — acceptance: catalogue, wizard,
  preview and lifecycle covered by programme tests
  (`lib/runs/programmes/programme_generator.dart`, `test/programme_*`).
- **US-P2 (partial-UX-hidden, fixed by #76 pending merge).** As a programme follower, I want Today to show today's
  planned run/strength sessions, start them in context, and mark completion
  without duplicates — acceptance: schedule/Today integration tests
  (`test/programme_schedule_test.dart`).
- **US-P3 (shipped).** As an athlete whose life changes mid-plan, I want
  adaptive progression to adjust future targets from completed work — and a
  visible explanation — acceptance: adaptive tests
  (`lib/state/progression_state.dart`, `lib/progression/adaptive.dart`).
- **US-P4 (shipped).** As a runner, I want structured intervals (warmup/work/
  recover/cooldown, repeats, distance or time steps, countdown cues), so
  sessions like 6×1 km run themselves — acceptance: runner advances across
  sparse ticks without losing overshoot (`lib/runs/intervals/interval_runner.dart`).

## Journey 4 — Share and export

- **US-E1 (partial-device).** As a runner, I want my run to leave the app as GPX
  (with Garmin TrackPointExtension heart rate) and FIT, so other tools can
  read it — acceptance: GPX/FIT decode-level tests incl. HR joins and
  freshness windows (`lib/runs/export/gpx.dart`, `lib/services/fit_export.dart`).
- **US-E2 (shipped).** As a strength athlete, I want CSV export of all sets
  (per-kind columns, correctly quoted) — acceptance: `exportCsv` tests
  (`lib/services/local_store.dart`, `test/export_test.dart`).
- **US-E3 (partial).** As a runner, I want the run visible in Health Connect
  with distance/duration and updated (not duplicated) on edit/delete —
  acceptance: write-back/guard code shipped (`HealthBridge.kt` path,
  `test/run_health_test.dart`); *device pass outstanding* (#10).
- **US-E4 (missing, by design).** As a connected runner, I want one-tap upload
  to Strava — acceptance: n/a. The app holds no `INTERNET` permission by
  design (README, manifest); the Strava sheet is a month-view export aid
  (`lib/screens/strava_sheet.dart`), not an upload. Revisit only with an
  explicit privacy-model decision.

## Journey 5 — Import, back up, restore (data sovereignty)

- **US-D1 (partial-device).** As a switching user, I want to import from Hevy,
  Strong, FitNotes, Fitbod, Lyfta, generic CSV and OpenGym backups (incl.
  lb/kg handling and slash-date files), so history survives leaving other
  apps — acceptance: `lib/services/workout_import.dart`,
  `lib/services/fitnotes_backup.dart`, import test suites.
- **US-D2 (partial-device).** As a self-hoster, I want a ZIP backup (state, runs,
  media, alarm sound) that restores on a clean install and rolls back cleanly
  on failure — acceptance: backup round-trip/rollback tests
  (`lib/services/backup_zip.dart`); drifted fields cannot abort a restore
  mid-apply; legacy run files are salvaged, unreadable ones quarantined,
  never deleted (`lib/runs/store/run_store.dart`).
- **US-D3 (partial-device, #66 code shipped).** As a data owner, I want to import GPX/TCX routes from
  other apps the way I export them — acceptance: GPX trackpoints (incl.
  `gpxtpx:hr`) and TCX laps import into `RunSession` (lap splits when present),
  malformed points skipped individually, truncated documents keep their
  complete prefix, and imported runs are never written back to Health
  Connect (`lib/runs/import/run_import.dart`, #64). Device file-pick pass
  outstanding.

## Journey 6 — Day-to-day surfaces

- **US-X1 (partial-device).** As a gym-goer, I want a home-screen widget (today's
  session/nutrition state) and custom rest-alarm sound, so the next action is
  glanceable — acceptance: `HomeWidget` data path
  (`lib/services/nutrition_widgets.dart`), alarm import (`AlarmStore`).
  *Widget rendering smoke check after the home_widget bump is outstanding.*
- **US-X2 (shipped).** As a returner, I want an interrupted workout/run
  offered for resume instead of lost — acceptance: live-session checkpoint
  restore tests (`lib/models/live_session.dart`, run snapshot tests).
- **US-X3 (partial).** As a new user, I want permissions and first-run flow to
  ask once, in context, with sensible defaults — acceptance: in-context
  permission requests shipped; *the onboarding ticket's remaining human
  review is outstanding* (#12, blocked).

## Gap analysis

Stories marked **missing** or **partial** block completion as follows.
Nothing here requires new product invention beyond the listed items.

| Gap | Stories affected | Tracker mapping |
|---|---|---|
| GPS recorder device acceptance (walk test, screen lock, kill/resume) | US-R2 (+ unblocks #6) | #3 (ready-for-human) |
| Real-strap BLE pass | US-R3 | #4 |
| 10 km render-time measurement | US-V4 | #8 |
| External FIT/GPX consumer opening + Health Connect device pass | US-E3 | #10 |
| Sleep card device pass incl. revoked permission | US-S1 | #11 |
| Onboarding/first-run human review | US-X3 | #12 (blocked) |
| CI `pull_request` runs never fire (no merge gate in CI) | all journeys' assurance | #42 (owner settings + prepared patch) |
| Dependabot disabled; formerly SDK-blocked majors | US-E1/US-X1 longevity | #43 (SDK stack #59–#63 landed on main via #73: Dart ^3.14, all majors bumped; CI FLUTTER_VERSION pin line still outstanding — workflow-scope push. Device passes per package still gated) |
| home_widget bump landing on main + widget smoke check | US-X1 | landed on main via #72 (`home_widget: ^0.11.0`); widget placement/render smoke check outstanding |
| GPX/TCX import | US-D3 | code shipped via #66 (#64); device import **not evidenced** in app data at last check (see docs/gap-audit.md) |
| Strava/upload connectivity | US-E4 | missing by design (no INTERNET permission); revisit only via privacy-model decision — not proposed |

### Resolved since first writing

- **GPX/TCX import for runs** — shipped via #66 (#64): GPX trackpoints and
  TCX laps import into `RunSession` with defensive per-point parsing.
