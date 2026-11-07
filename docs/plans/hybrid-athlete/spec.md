---
id: hybrid-athlete-one-activity-model
title: "Hybrid athlete: one activity model behind every summary"
state: open
labels: [ready-for-agent]
created: 2026-11-07
---

# Hybrid athlete: one activity model behind every summary

## Problem Statement

GymMane is a strength-training app that has had cardio bolted onto it. Runs and
rides record well, but they live in their own store and their own screens. The
summary surfaces — Home's Today and week stats, History, Progress, Profile,
share cards, export — compute everything from gym sessions, so a run is only
visible where a bespoke widget was written for it. A run does not count as a
session, does not colour the consistency heatmap, and does not extend a streak
until special-case code is added getter by getter.

Folding a run into the gym log as a session is not the answer either: a session
contributes sets, tonnage, muscle load and distance "PRs", so a run would inflate
numbers the athlete never lifted. The result is two training logs, two day
rules, two heart-rate readers, two lifecycle behaviours, and a summary layer
that cannot honestly call itself one app.

A hybrid athlete — lifting and running in the same week — needs one answer to
"what did I do", with strength and cardio as peers that each keep their own
detail.

## Solution

Introduce one `Activity` domain: a kind (strength or cardio) with a kind-specific
payload, a shared identity and shared metrics that mean the same thing for both.
Put one repository behind it, deepening the existing `TrainingLog` seam, over
two storage adapters that keep the current on-disk formats. Build one summary
component parameterised by kind, and move the summary surfaces onto the
repository one stage at a time.

Runs count as sessions and duration and distance; they never count as sets or
tonnage. Strength keeps its volume; cardio keeps its distance. No cross-kind
"load" number is invented in this work.

Existing data migrates once, idempotently, with the old stores readable for a
release and a backup taken first.

## User Stories

1. As a hybrid athlete, I want a run and a lift to appear in the same day, so
   that I can see what I actually did without opening two parts of the app.
2. As a hybrid athlete, I want a run to count as a training session, so that my
   session count, streak and weekly goal reflect the training I did.
3. As a hybrid athlete, I want a day with only a run to colour my consistency
   heatmap, so that rest days and cardio days look different.
4. As a hybrid athlete, I want a run never to add tonnage, sets or muscle load,
   so that my lifting numbers stay honest.
5. As a hybrid athlete, I want History to show runs and workouts in one
   chronological list, so that the month reads as a month of training.
6. As a hybrid athlete, I want to open a run or a workout from that list, so that
   each kind keeps its own detail.
7. As a hybrid athlete, I want Home's Today to lead with what I did or plan to
   do today regardless of kind, so that the first screen is about today, not
   about lifting.
8. As a hybrid athlete, I want the week's summary to show sessions, time and
   distance for both kinds, so that a week of running is not invisible.
9. As a hybrid athlete, I want Progress to keep volume for lifting and add
   duration and distance for cardio rather than mixing units, so that the charts
   remain truthful.
10. As a hybrid athlete, I want to filter Progress by kind, so that I can read
    the strength story and the cardio story separately.
11. As a hybrid athlete, I want my average and maximum heart rate visible for
    both kinds where I recorded it, so that intensity is comparable even when
    tonnage is not.
12. As a hybrid athlete, I want to correct a run's name or type and see the
    change in every summary, so that editing does not require visiting two
    screens.
13. As a hybrid athlete, I want to delete an activity and have every summary
    update, so that stale numbers do not survive a delete.
14. As a hybrid athlete, I want the app to migrate my existing workouts and runs
    once, without losing any, so that upgrading does not cost me history.
15. As a hybrid athlete, I want the migration to be reversible for a release, so
    that a bad upgrade does not destroy data I cannot recreate.
16. As a hybrid athlete, I want backups to include both kinds and restore to
    replace rather than accumulate, so that restoring a backup gives me exactly
    that backup.
17. As a hybrid athlete, I want "reset all data" to clear runs as well as
    workouts, so that the promise on the label is true.
18. As a hybrid athlete, I want a saved run to trigger a backup, so that cardio
    is protected like lifting.
19. As a hybrid athlete, I want the app to keep working with no network, so that
    recording and reviewing stay offline as they are today.
20. As a hybrid athlete, I want a run I recorded before this change to keep its
    route, splits and heart-rate samples, so that migration is not a downgrade.
21. As a hybrid athlete, I want a workout that contains only cardio exercises to
    be treated as cardio in summaries, so that a treadmill session is not
    counted as lifting volume.
22. As a hybrid athlete, I want a day that crosses midnight to be attributed to
    the day it started for both kinds, so that a late run and a late workout
    agree.
23. As a hybrid athlete, I want the summary component to look the same whichever
    kind it shows, so that the app reads as one product.
24. As a hybrid athlete, I want a run's detail screen to keep its route, splits,
    laps and zones, so that unifying summaries does not flatten cardio detail.
25. As a hybrid athlete, I want the app to say when an activity store cannot be
    read instead of showing wrong totals, so that I can trust the numbers I see.
26. As a developer, I want one repository seam to test against, so that summary
    behaviour is tested once rather than per screen.
27. As a developer, I want the on-disk formats to stay as they are through the
    migration, so that the change is reversible and upstreamable.
28. As a developer, I want the fork's upstream boundary respected, so that the
    feature can still be proposed upstream.

## Implementation Decisions

### Domain

- `Activity` is one entity with `kind: strength | cardio` and a sealed payload.
  `LoggedSession` becomes the strength payload; `RunSession` becomes the cardio
  payload.
- Identity is derived, not stored: `kind:startMs` (ADR 0002). No id is written to
  either store, which keeps both formats unchanged; a run's stored id stays on
  its payload for file access.
- Shared fields on every activity: start, duration, name, note, average and max
  heart rate. Name and note are optional and shared; a strength session simply
  carries no note until one is written. Samples and zone time stay in the cardio
  payload.
- `duration` means the whole session for strength and **moving** time for cardio;
  elapsed time remains available on a cardio payload for detail, never used in
  summaries.
- Day attribution is start-based for both kinds (a session's start is its date
  minus its duration). This matches today's behaviour and the running spec.
- Classification: a run is cardio by type; a gym session is cardio when all its
  exercises are cardio by the existing catalogue check, strength otherwise. A
  mixed session is strength; an empty session is strength, counts as an
  activity and as time, and adds no sets or volume.
- Shared metrics are duration, activity count, trained days and the heart-rate
  fields (average and max). Distance is cardio-only; volume, sets and muscle
  load are strength-only and must never be computed from a cardio entry. Zone
  time is payload detail, not a summary metric.

### Metrics

- A summary totals a closed vocabulary, one entry per metric, each declaring a
  scope (shared | strength-only | cardio-only), a canonical unit (seconds,
  metres, kilograms, count, bpm) and an aggregation rule (sum, maximum, mean,
  entry count, distinct days): duration, distance, volume, sets, average and max
  heart rate, activity count, trained days.
- Per-kind adapters supply readings for what an activity can truthfully supply;
  `SummaryMetrics.of(activities)` applies the aggregation once. Surfaces own
  labels, display units and formatting; the domain never produces display
  strings.
- Absent is not zero: a metric is present only if at least one activity supplied
  it; an empty range reports count and duration as zero and everything else
  absent. A cardio-only range has no volume, not 0 kg.
- A chart series names exactly one metric; a kind-specific metric requires a
  kind filter, so volume and distance can never share a series.
- Pace, speed, e1RM and other per-activity formulas are computed by the surface,
  not the vocabulary. Average and max HR are shared fields; zone time stays in
  the cardio payload and is never aggregated.
- A cardio-classified gym session supplies distance from its set `km` when
  present, and no sets or volume. The cardio adapter reads both payload shapes.

### Repository (the single seam)

- Deepen `TrainingLog` into the repository: it is the one interface callers and
  tests use. Reads are `activitiesOn(day)`, `activitiesInMonth`,
  `activitiesInWeek`, `activitiesInRange` and `activityById`; writes are `save`
  and `delete`; lifecycle is `digest`, `clear`, `replaceAll`, `hydrate`. No
  query object: summaries filter what they are given.
- The repository **owns every write for both kinds**, delegating to the session
  store and the run store. Callers stop touching either store, so every write
  refreshes the cache and notifies once. Writes persist first, then notify; a
  failed save never leaves a summary showing a value the store does not hold.
- In-memory state is asymmetric on purpose: gym sessions are read live from the
  session list that is already the source of truth, and run summaries are cached
  by the repository because they come from files. Nothing is duplicated, and
  only the run cache needs refreshing.
- `save` rejects a second activity of the same kind with the same start (ADR
  0002) and returns the failure; import paths merge explicitly, because they
  know the provenance.
- It remains read cheap and write explicit: saving an activity updates the cache
  and notifies once. It is a `ChangeNotifier`; widgets subscribe through
  `Listenable.merge([fit, TrainingLog.instance])`. **The repository must not
  forward another notifier's notifications synchronously** — that path already
  rebuilt a deactivating sheet and tripped Flutter's `dependents is empty`
  assertion on device.
- Failure mode: if a store cannot be read the repository degrades to the other
  kind, records the degradation, and never renders wrong totals. A corrupt
  record is skipped, not fatal.

### Storage adapters

- Two adapters behind the repository: gym sessions keep the preferences blob and
  its schema; cardio keeps one JSON file per run plus a rebuildable index. Spec
  invariant 3 holds — runs never enter the gym blob.
- The repository is the only place that knows there are two stores.
- The persistence formats do not change in this work; the migration moves data
  between in-memory models, not between schemas, which is what makes rollback
  cheap.

### Migration and rollback

- **There is no data migration.** Activities are derived on read from the two
  unchanged stores; the one-shot step is a guarded **activation**. It takes a
  backup, validates or rebuilds the run index, and records `hybridModelV1`. It
  writes no session, no run and no new store.
- It runs after `loadFromStore()` and after `migrateOutdoorCardioOnce()`, before
  first paint, under its own marker. A fresh install records the marker without
  a backup; an upgrade backs up first. The gate never blocks the hybrid model: a
  missing marker means "retry next launch", not "run the old UI".
- The backup is the existing `buildBackupZip()` — `gymmane.json`,
  `runs/<id>.json` and media — taken immediately before. If it fails, the step
  does not run and the marker stays unset. It participates in the existing
  auto-backup rotation and is a belt-and-braces check, not the only copy.
- Cardio exercises inside gym sessions are classified, never extracted: an
  all-cardio session is cardio at read time and its sets stay in the blob; mixed
  and empty sessions are strength. `migrateOutdoorCardioOnce` remains the only
  data-moving migration.
- `migratedFrom` stays on the run payload, visible in run detail; the Activity
  adds no provenance field.
- Rollback is installing the previous build: the stores are byte-identical and
  it reads them as before. Deleting the marker re-runs the activation on a later
  build; there is no downgrade migration and no restore-on-rollback.
- Failure degrades: a corrupt store is skipped, the other kind still renders,
  the marker stays unset and the step retries; it never rewrites good data.

### Summary layer

- One summary component parameterised by kind, with per-kind adapters supplying
  readings of the metric vocabulary. Strength and cardio share layout, ordering
  and density rules; the adapter's readings fill the slots a kind can supply,
  and only the numbers and detail route differ.
- The prototype settled the shape: a card with a fixed three-slot stat strip.
  Strength fills time / sets / volume; cardio fills moving / distance / pace; an
  absent metric collapses rather than rendering zero. The month card keeps four
  tiles and swaps the kind-specific pair under a filter. One layout is enough;
  there is no separate cardio card and no lighter cardio density.
- Surfaces move in stages, each landing green:
  1. Repository deepened, `History` and the day sheet on it (already partly
     true), summaries reading it.
  2. Home's Today and week stats: a Today-first hero that leads with what was
     done or planned, whichever kind; the remaining kind is the primary start
     after one is done; a rest day offers two equal optional starts; the week
     card keeps four separate tiles and a time-by-kind stack, with distance and
     volume never sharing a series.
  3. Progress: an All / Strength / Cardio filter; the hero follows the filter
     (time / volume / distance); time-by-kind in All; cardio distance, pace and
     average-HR trends; strength cards hidden in Cardio; volume, sets and PRs
     stay strength-only; no cross-kind load number.
  4. Profile, share cards, sticker, report and export.
- Charts never mix units in one series. A kind filter is the way to read either
  story.

### Lifecycle

- **Trigger is parity.** A new activity of either kind, debounced like a workout,
  triggers the workout-mode backup. Edits and deletes do not trigger, so a
  delete cannot rotate a post-delete snapshot over the pre-delete copy.
- **Digest covers both kinds.** The repository digest drives the CRC, so a
  run-only change produces a new zip in the daily and weekly modes too.
- **Restore replaces.** A run-aware zip is a snapshot: runs are pruned to its
  set and the index is rebuilt. Gym data applies as replace today.
- **Zips are versioned.** New backups record that they are run-aware. An old zip
  without the marker restores gym data and keeps runs, with a visible note; a
  run-aware zip, even with zero runs, replaces runs.
- **Reset and clear-workouts cover both kinds.** Reset also clears the run
  directory, checkpoints and the activation and outdoor markers; clear-workouts
  clears both and its confirmation names both. Bodyweight, measures and settings
  stay.
- The recording checkpoint is not an activity: restore keeps it, reset clears
  it, and the index rebuilds either way.
- Activities created before this work are activities on read (ADR 0005) and need
  no special lifecycle case.

### Upstreamability

- Hybrid logic lives in `lib/log/`; `lib/widgets/progress/` holds the current
  Progress cards moved unchanged. A shared file may gain an import, a wiring
  line, a route entry or a one-expression delegation — never a kind switch, an
  aggregation, a formatter or new state. If it needs more, the code moves to
  `lib/log/` and the file calls it.
- Frozen: `models/workout.dart` (`LoggedSession` and the blob schema,
  invariant 3), `runs/model/run_session.dart` and both on-disk formats.
  `lib/runs/**` is fork-local otherwise.
- Delegation files: `fit_state` (session adapter and repository wiring),
  `stats_state` (hybrid getters read `SummaryMetrics`), `home_screen`,
  `history_screen`, the write call sites, and the settings/profile/share/report
  call sites. `main` and `app_shell` are wiring only.
- One replacement: Progress. Its private cards move to `lib/widgets/progress/`
  in a mechanical commit; the hybrid screen lives in `lib/log/ui/progress/` and
  is routed from `app_shell`; `progress_screen.dart` keeps only the sheets other
  screens import.
- Writes: `FitState` and `RunStore` stay the storage adapters; the repository
  calls them, persists, then notifies once. Neither learns about the other kind.
- Grandfathered seam code — `_activityDays` in `stats_state` and the
  `TrainingLog` construction in `fit_state` — moves behind the repository and
  metrics in stage 1.
- The boundary is checked by review: each shared-file hunk is an import, a
  wiring line, a route entry or a one-expression delegation, and the PR records
  `git diff --stat` for those files. New tests live under `test/log/`.

## Testing Decisions

- Good tests here assert external behaviour at the repository seam: what a day
  contains, what a month totals, which days count as trained, what happens when
  a store is unreadable. They must not assert private helpers or widget internals.
- The repository is tested directly for: day/month queries across both kinds;
  runs adding count and duration but never sets or volume; classification of an
  all-cardio session; start-based day attribution across midnight; degrading to
  one kind when the other store fails; activation idempotency (a set marker makes
  the second run a no-op, and the step writes neither store).
- The summary component is tested as a widget with fixtures fed through the
  repository: a strength-only day, a cardio-only day, a mixed day, and a month
  card with both.
- The metric fold is tested directly: a cardio-only range reports no volume and
  a strength-only range no distance; an empty range reports zero count and
  duration with every other metric absent; two activities on one day are two
  activities and one trained day; an all-cardio session contributes distance and
  no sets or volume.
- Progress is tested per view: All exposes no volume or distance series and one
  time-by-kind series; Cardio omits the strength cards and shows distance, pace
  and average HR; Strength omits the cardio cards; an empty kind hides its cards
  rather than rendering zeros.
- Lifecycle is tested at the seam: a new activity of either kind triggers one
  backup; a run-only change alters the digest; a run-aware zip restores and
  prunes runs, an old zip keeps them; reset clears both stores and the markers;
  clear-workouts clears both kinds and keeps the checkpoint.
- Home is tested for the Today rule: the hero leads with the done or planned
  activity whichever kind; after a lift the run action is primary; a rest day has
  two optional starts and no primary; the week card has no mixed-unit series.
- Prior art to follow: the current repository tests (`training_log_test`,
  `training_log_stats_test`), the run detail widget tests, and `history_test`
  for a screen on real state.
- No golden tests. Device verification is a separate manual pass for recording
  behaviour that tests cannot reach.

## Out of Scope

- A cross-kind training-load metric (TRIMP, sRPE) — deliberately deferred.
- Health Connect write-back for runs and FIT/Strava export of cardio.
- Intervals as an Activity-level concept.
- Sleep and readiness at the activity level.
- Multi-sport activities.
- Live map, tiles, segments, matched activities, social.
- Watch recording and always-on screen.
- Changing the on-disk formats.

## Further Notes

- Domain vocabulary lives in `GLOSSARY.md`; the storage rationale in
  `docs/adr/0001-two-stores-one-seam.md`; the metric contract's rationale in
  `docs/adr/0003-activity-metrics-are-a-closed-vocabulary.md`; the running
  feature's constraints in `docs/plans/running/spec.md` (invariants 3 and 4).
- The wayfinder map `docs/wayfinder/hybrid-athlete.md` records how each decision
  this spec defers was settled and the fog it still defers.
- Device evidence behind the problem: a run saved at 17:50 on 6 Nov 2026 was
  invisible outside History until the aggregates were patched, and folding it in
  as a session would have added sets, quad heat and a distance "PR".
