# Running-centric programmes: session library and multi-week schedules

Status: implemented 2026-12-27 (#21–#25). Research:
[`training-research.md`](training-research.md). The next slice (catalogue,
tailoring, unified schedule, editor and adaptive progression) is specified in
[`programme-tailoring.md`](programme-tailoring.md), which supersedes this
file's weekly-plan independence, standalone Running block, and no-generator
clauses.

## Problem

GymMane can record runs and strength sessions, and can plan a repeating
week of strength routines. It cannot express a running-centric training
programme: a multi-week schedule of run sessions (easy, threshold, VO₂max,
long, marathon pace) and strength routines, with phases, scheduled days and
sessions that start from the plan. Users currently keep running plans in
spreadsheets or paid apps.

## Outcome

A user can import or create a running-centric programme and follow it in
GymMane:

- the programme has weeks and phases (e.g. base, build, peak, taper);
- each day can hold one or more programmed sessions, each either a **run
  session** or a strength **routine** (doubles and run + lift days work);
- Today shows today's scheduled sessions; starting a planned run opens the
  run flow prefilled with the session, and finishing it marks the slot done;
  starting a routine works as today and can mark its slot done;
- programmable sessions carry a purpose, structure and intensity target (HR
  zone, pace range/race-pace name, or effort); the session catalogue includes
  the existing runner-sessions pack and can be edited/imported;
- existing routines, weekly plan, adaptive progression and the adaptive
  **Running block** continue to work unchanged.

## Non-goals (v1)

- No bundled copies of copyrighted coach plans (Higdon, Pfitzinger, Daniels,
  Hansons, FIRST, Scullion's paid 262 plan, Orta's coaching plans). Bundled
  fixtures must be original GymMane structures with cited sources.
- No automatic periodisation generator or race-date plan builder.
- No new physiology model or rewrite of adaptive progression.
- No per-step auto-pacing/audio guidance beyond the existing interval cue
  engine; pace/effort targets are displayed and can be followed manually.
- No integration changes for Health Connect, widgets or sharing in this spec.

## Domain model

Terms live in [`GLOSSARY.md`](../../../GLOSSARY.md). In short:

- **Routine** — existing strength workout (exercises, sets, plans).
- **Programmed session** — a planned slot content: a **Run session** or a
  strength **Routine**. Not an Activity.
- **Run session** — a structured run template with purpose, steps and
  intensity target. Reuses and extends the existing `IntervalTemplate`
  (blocks of time/distance steps) so the run recorder and cue engine keep
  working.
- **Programme** — a multi-week schedule of Programmed sessions grouped into
  **Phases**, with a start date and an active state. Distinct from the
  existing `weeklyPlan` (repeating weekday routines) and from the adaptive
  `RunningBlock` (four-week weekly-distance target).

### Run session fields (proposed)

Extends the current `IntervalTemplate` shape (`id`, `name`, `sport`,
`blocks` of steps with `kind`, `seconds|meters`, optional `zone`):

- `purpose` — one of: `recovery`, `easy`, `steady`, `threshold`, `vo2max`,
  `speed`, `long_run`, `marathon_pace`, `test`, `cross_training`, `strength`,
  `other`.
- `notes` — free text shown before/during the session (e.g. "stay relaxed,
  last 2 km steady").
- `source` / `licence` — optional attribution for imported sessions.
- Per-step **intensity target** in addition to the optional HR zone:
  - `hrZone` (existing `zone` 1–5), or
  - `pace` range in seconds per km (displayed in the user's units), or
  - `racePace` name (`easy`, `steady`, `threshold`, `mp`, `interval`,
    `strides`), or
  - `effort` free text (e.g. "comfortably hard", "fast relaxed").
  A step may carry a target and/or HR zone; the run screen displays it
  alongside current pace/HR. No target is required for recovery/cool-down
  steps.

### Programme fields (proposed)

- `id`, `name`, `source`, `licence`, `notes`.
- `weeks`: ordered list of weeks; each week has `phase` label and `days`
  keyed by weekday (1–7). Each day is an ordered list of slots:
  `runSessionId` or `routineId` (plus optional label/order), so a day can have
  a morning run and an evening lift or two runs.
- `startDate` (local calendar day the programme's week 1 begins) and
  `active` state; a user may keep multiple saved programmes but one active.
- **Completion state** keyed by `(programmeId, weekIndex, weekday, slotIndex)`
  with an optional linked activity/run id and a completed timestamp; manual
  mark-done and undo are supported.
- Persisted in the existing settings blob (`gymmane_v1`), including through
  backup/export/restore and reset, with schema versioning for forward changes.

### Scheduling rules

- Today shows the active programme's sessions for today's local day; runs
  and strength routines both appear with their purpose/title.
- Starting a planned run sets `RunSetup` and the recorder's `interval`
  template from the run session, carries the programme slot reference, and
  links the saved `RunSession` back to that slot so completion is recorded
  once (re-saving/editing does not double-complete).
- Starting a planned strength routine opens the existing routine/session flow;
  completing it links to the slot via the existing saved session/activity key
  plus the slot reference.
- Sessions can also be started ad hoc (no programme) as today.
- On a day with multiple sessions, each slot completes independently; order
  is display-only unless noted.
- The existing repeating `weeklyPlan` remains for users without a programme;
  when an active programme has sessions for today, Today shows those in
  addition to (not instead of) ad-hoc start actions. The adaptive
  `RunningBlock` weekly distance target is independent of the programme and
  remains opt-in via adaptive progression.

### Import / export (proposed)

Extend the existing plan/runner-pack import JSON rather than create a second
silo. Current pack has top-level `name`, `routines` and `intervalTemplates`;
add optional `programmes` with the fields above and extended run-session
metadata (`purpose`, `notes`, `source`, step targets). Preview shows
programme weeks/days, missing exercise/session references and owned
duplicates, matching the existing plan import sheet. Applying is idempotent
by stable names/ids where practical; source/licence is stored on imported
objects. An original GymMane starter programme fixture proves the schema
without imported copyrighted schedules.

## User stories

1. As a runner, I can import a programme and see its weeks and phases.
2. As a hybrid athlete, I can schedule a run session and a strength routine
   on the same day, including a double run day.
3. As a user, I see today's scheduled sessions on Today and can start the
   planned run or routine from there.
4. As a runner, I see a session's purpose and structure (e.g. 4 × 7 min at
   LT2, 30 km progressive, 2 × 10 km MP) before and during the run.
5. As a runner, I can use a pace range or effort target when I do not have
   reliable HR zones (and HR zones when I do).
6. As a user, finishing a planned session marks it done; I can undo or mark
   done manually, and editing a saved run does not create a second completion.
7. As a user, I can keep my existing routines, weekly plan and adaptive
   Running block while using a programme.
8. As a user, importing a pack with missing exercises or sessions previews
   what will be skipped rather than failing the whole import.
9. As a maintainer, bundled programmes are licence-clean and carry source
   attribution; user-imported plans are stored as user data.

## Acceptance / definition of done

- A programme with weeks, phases, mixed run + strength days and a double day
  imports, persists across reload and survives backup/restore/reset.
- Today shows today's slots; starting a planned run prefills the session and
  saving completes the right slot; starting/completing a routine completes a
  routine slot; undo works; editing the run does not duplicate completion.
- A run session with a pace target and a run session with an HR zone both
  display their target; existing interval templates still work at run start.
- Existing weekly routine plan and adaptive Running block tests continue to
  pass; `flutter analyze` and the full suite are green.
- The starter fixture is original structure with sources listed in the
  research note / fixture notes, and no paid plan text is bundled.

## Implementation slices

1. **[#22](https://github.com/scotthawes/miles-and-metal/issues/22) — Session library and run targets**
   — extend run templates with purpose, notes, source and step intensity
   targets (pace/race-pace/effort alongside HR zone); support strength session
   references; seed from the existing runner-sessions pack and surface
   purpose/target at run start.
2. **[#23](https://github.com/scotthawes/miles-and-metal/issues/23) — Programme model and persistence**
   — add Programme/phase/week/day-slot state, active programme, completion
   state and undo, serialization, backup/reset integration.
3. **[#24](https://github.com/scotthawes/miles-and-metal/issues/24) — Programme import/export and starter fixture**
   — extend the existing pack parser/preview/apply with `programmes` and
   extended run-session fields; add an original licence-clean starter
   programme fixture + tests.
4. **[#25](https://github.com/scotthawes/miles-and-metal/issues/25) — Programme schedule and Today integration**
   — programme screen/active week view, Today scheduled sessions (run +
   strength), start planned run/routine prefilled, completion link and undo.

Dependencies: 2 and 4 depend on 1; 3 depends on 1–2; 4 depends on 2.
