# Programme catalogue, tailoring, unified schedule and editor

Status: proposed 2026-12-27. Builds on [`programmes.md`](programmes.md) and
[`training-research.md`](training-research.md).

This spec is the design contract for the next programme slice: making
programmes discoverable, generated from the user's level/goals, unified with
the weekly routine plan, manually editable, and driven by the existing
adaptive progression engines.

## Relationship to `programmes.md`

`programmes.md` defined the programme model, import/export, schedule view and
Today integration (#21–#25). This spec deliberately changes four of its
choices:

- **Weekly plan is folded into programmes.** The old repeating `weeklyPlan`
  becomes a built-in undated programme named **My weekly plan**; there is one
  active programme at a time. The old independence rule is superseded.
- **The adaptive Running block is folded into programs for programme users.**
  A running/hybrid programme owns phase-aware weekly run volume; the old
  four-week Running block remains only as the legacy path without an active
  programme.
- **Auto-generated periodised plans are in scope.** The earlier "no automatic
  periodisation generator" non-goal is superseded.
- **Bundled programme content is not required.** No newly authored GymMane
  starter programmes ship as user-facing content. Existing gym templates and
  the existing runner-session pack remain as libraries; plans are composed by
  rules from them. The starter JSON fixture stays for tests/docs only.

The licence rule is unchanged: no copied coach schedules (Higdon, Pfitzinger,
Daniels, Hansons, FIRST, Scullion 262 or Orta coaching plans). Families are
named functionally with cited inspiration and provenance notes.

## Problem

GymMane is a gym-first app, not a running-only app. Users may train gym only,
running only, or both. The programme engine exists, but:

- programmes are hidden behind an icon and require importing JSON;
- there is no way to see which programme families are available or which fits
  the user's goal, training profile, schedule and equipment;
- programmes are static: they do not tailor to level, goals, history,
  availability, session time or equipment, and do not adapt from logged work;
- the repeating weekly routine plan and programmes are two separate schedule
  concepts;
- generated programmes cannot be edited in the app.

## Outcome

- A user opens **Programmes** from Routines or Today, sees the available
  programme families filtered/ranked for them, picks one, answers a full setup
  wizard (prefilled from history), previews a generated periodised plan and
  saves/activates it.
- The user can create a blank programme or fully edit a generated one.
- There is one schedule model: undated/repeating plans and dated programmes
  are both programmes; one is active at a time.
- Generated routines and run sessions are reusable library entries grouped by
  plan/phase, and existing adaptive progression updates future programmed work
  where appropriate.
- Anything imported in the old pack format, old backups and old weekly-plan
  data continue to work.

## Non-goals (v1)

- No copied or bundled copyrighted coach schedules; no claim of coach
  endorsement.
- No doubles or elite mileage prescriptions; general-population safety caps.
- No physiological lab model, HRV readiness or medical advice. Generated plans
  are training suggestions with a visible note to adjust to how the user feels.
- No inline editing of interval steps or exercise set plans inside the
  programme editor; reuse the existing interval and routine editors.
- No reusable custom family/template library beyond normal programme
  import/export/share.

## Unified schedule model

### One schedule model

- A **Programme** is either:
  - **Undated/repeating** (no `startDate`, one repeating week; e.g. built-in
    **My weekly plan**), or
  - **Dated** (start date, ordered weeks and phases, e.g. a generated or
    imported plan).
- Only one programme is **active** at a time and drives Today and the schedule
  view. Other programmes remain saved and selectable from the Programmes
  screen.
- Existing `weeklyPlan` entries (including `planExtras` multiple routines on a
  weekday, in their existing order) migrate once into the built-in undated
  programme `id: 'my-weekly-plan'`, name `My weekly plan`. If there was no
  active programme, My weekly plan becomes active so old Today behaviour is
  preserved.
- The old routine weekday toggles in the routine editor continue to exist and
  edit **My weekly plan** (add/remove routine slot). If a dated programme is
  active, a short hint explains the change belongs to My weekly plan.
- Old `weeklyPlan` data, backups and plan exports remain readable; migration is
  idempotent and schema-versioned.

### Slot model extensions

- A strength slot can carry optional planned set/target overrides for that
  week/phase (so phases and deloads can vary volume/load) and a manual-edit
  marker per exercise target.
- A run slot can carry optional session overrides or reference generated run
  session library entries grouped by plan/phase.
- Programme metadata records optional `familyId`, goal, level, setup snapshot,
  provenance/source notes and generated timestamp so the UI can explain a plan
  and regenerate it. Imported/edited programmes work without this metadata.
- Editor operations are state-layer methods with persistence and tests:
  add/duplicate/delete week, edit/rename phase, add/remove/reorder day slot,
  assign routine/run session, rename/notes/start date, import/export/share.

## Programme families (v1)

All families are deterministic rules from the library, not authored schedule
text. Functional display names with a source/inspiration detail line:

**Gym-led families (existing templates, all available):**
Full Body, Push Pull Legs, Arnold Split, Upper Lower, ABCD Split, ABCDE Split,
StrongLifts 5×5, Starting Strength, Recommended Routine, No Kit, GZCLP, PHUL,
Reddit PPL, Ivysaur 4-4-8.

**Running/hybrid research-backed families (3):**

1. **3 Quality Runs + 2 Lifts** (FIRST-style) — three key runs (intervals,
   tempo, long) plus two strength/cross-training days; sources: research note
   §5.1, FIRST / Run Less, Run Faster.
2. **80/20 Distance + Maintenance Lifts** — mostly easy aerobic volume with
   two quality sessions and up to two maintenance lifts; sources: §1, §5.1, §6,
   80/20 Endurance.
3. **2Q-Style Performance** — two quality sessions plus easy volume and
   optional lifts; sources: §5.1, Jack Daniels Running Formula / 2Q.

Supported running goals: **general base, 5K, 10K, half marathon, marathon**.
The available list is filtered/ranked by the user's goal and existing training
profile (lift/run/ride, aim); gym-only, running-only and hybrid users are all
first-class.

## Full setup wizard

Inputs (history prefilled where available, all editable):

- **Goal** — gym/strength, running goal/distance (with optional event date),
  or hybrid.
- **Level** — Beginner / Intermediate / Advanced, suggested from logged
  training history and editable.
- **Recent race time/pace** — optional; used for running guidance, never
  fabricated if unknown.
- **Current weekly volume** — run distance/sessions and lifting frequency,
  prefilled from logged activity, editable.
- **Availability** — preferred/available weekdays, preferred long-run or key
  day, strength-day preference, maximum session minutes.
- **Equipment tier** — full gym, home weights/bands, or bodyweight/minimal.
- **Start date** — defaults to today, editable.

History prefill is a draft suggestion only; the user confirms or edits every
value. Empty history simply leaves fields blank with sensible defaults.

## Generation rules

- **Duration:** each family has a default length (e.g. gym block 6–8 weeks,
  hybrid 8 weeks, running 12–16 weeks). Event date is optional; when present,
  phases are fitted backwards from the event within safe minimum/maximum
  weeks. Start date defaults to today.
- **Phases:** family-specific phase patterns scaled to length. Gym:
  accumulation → intensification → deload. Running/hybrid: base → build →
  peak → taper, with recovery/deload weeks; short plans compress phases
  without dropping taper.
- **Levels:** Beginner / Intermediate / Advanced control run days, quality
  session count, volume ramps, strength sets and progression speed.
- **Safety caps:** no doubles; quality runs max 2–3/week; run days max 5–6;
  conservative ramps and deloads; no elite mileage. Advanced gets more volume
  than Beginner but not Orta/Scullion doses. Plans show "training suggestion —
  adjust to how you feel" and source details.
- **Equipment substitution:** keep template exercises when available; otherwise
  substitute from the exercise catalog by matching primary/secondary muscle
  focus and difficulty.
- **Scheduling/spacing:** respect preferred long/key day and strength days
  where possible; keep heavy lower-body lifting away from immediately before
  key runs and long runs; warn when constraints force a clash. Every day slot
  is a run session or routine; multiple sessions/day remain supported for
  imported/manual plans, but the generator itself does not prescribe doubles.
- **Library entries:** generated routines appear in Routines grouped by
  plan/phase (e.g. `Marathon · 80/20 · Base`), and generated run sessions in
  the interval library tagged with plan/source; the programme references them.
  They remain editable/reusable.
- **Preview:** show weeks, phases, sessions, estimated session time, source
  notes and warnings; user can regenerate or save/activate.

## Adaptive progression inside programmes

- **Lifting:** after a programme-linked strength session is filed, the existing
  adaptive rule computes the next target; it updates the matching exercise's
  future non-manual slot targets in that programme and the routine default.
  Targets manually edited by the user are not overwritten until reset.
- **Running:** the programme owns phase-aware weekly run volume. Starting from
  current weekly volume, future weeks progress within the phase plan; a
  completed week at/above target advances, a missed week holds/scales back, and
  recovery/taper weeks override the ramp. The old standalone four-week Running
  block remains only for users without an active programme; programme users see
  the programme's adaptive weekly target instead.
- Existing adaptive lifting settings/opt-outs and running block legacy tests
  continue to pass.

## Manual programme editor

- Start from blank or edit a generated programme.
- Edit weeks (add, duplicate, delete), phases (rename/edit/resize), days/slots
  (add, remove, reorder), assign existing routines or create/edit a routine via
  the existing editor, assign existing run sessions or build/edit via the
  existing interval builder.
- Rename, notes, start date, delete, activate; export/share a pack compatible
  with the existing import sheet.
- Slot target overrides are editable; manually edited targets are marked so
  adaptive progression respects them.
- Missing references and phase/week edge cases stay readable and never crash.

## Persistence and compatibility

- Persist all model, migration, generated metadata, adaptive programme state
  and editor edits in the existing settings blob with schema versioning;
  backup/restore/reset included.
- Existing tests for weekly plan, routines, adaptive progression, Running
  block, import/export, backup/restore and programme scheduling stay green.
- Old exports/imports remain accepted; new fields are optional.

## Acceptance / definition of done

- A fresh or migrated user can browse families, see gym/running/hybrid options
  ranked by goal, complete the prefilled full setup, preview and save a
  generated plan.
- Generated plans have family-specific phases scaled to length, use library
  sessions grouped by plan, respect level caps/equipment/availability/spacing,
  and show source/provenance.
- The legacy weekly plan migrates to My weekly plan without losing weekday
  assignments; old Today behaviour is preserved; routine weekday toggles edit
  My weekly plan; one active programme drives Today/schedule.
- A blank or generated programme can be fully edited structurally and
  exported/imported; missing slots are readable.
- Completing planned work updates future lifting slot targets (manual targets
  win) and drives phase-aware running volume; legacy Running block behaviour
  without an active programme is unchanged.
- `flutter analyze` clean and full test suite green.

## Implementation slices

Tracked in GitHub under parent issue [#26](https://github.com/scotthawes/miles-and-metal/issues/26):

1. [#27](https://github.com/scotthawes/miles-and-metal/issues/27) — **Unified schedule
   and programme model extensions** — migration of `weeklyPlan` to undated
   `My weekly plan`, one-active model, routine weekday toggle mapping,
   schema/backup/export compatibility, slot target/metadata fields and editor
   state APIs.
2. [#28](https://github.com/scotthawes/miles-and-metal/issues/28) — **Catalogue and
   generator engine** — family definitions/provenance, phase patterns,
   level/safety/equipment/spacing rules, history-derived suggestions,
   generation of grouped routines/run sessions and programme weeks; pure logic
   and tests.
3. [#29](https://github.com/scotthawes/miles-and-metal/issues/29) — **Catalogue,
   wizard and preview UI** — Routines/Today entry points, family
   browse/filter/rank, full setup wizard with prefilled history, preview,
   regenerate/save/activate.
4. [#30](https://github.com/scotthawes/miles-and-metal/issues/30) — **Full manual
   programme editor** — blank/generated editing UI, week/phase/day/slot
   operations, reuse routine/interval builders, export/share.
5. [#31](https://github.com/scotthawes/miles-and-metal/issues/31) — **Adaptive
   progression integration** — lift target propagation and manual override
   protection, phase-aware running volume with hold/scale/deload/taper,
   Running block suppression for programme users.
