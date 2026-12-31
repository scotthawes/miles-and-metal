# Programme choice audit — every user option in the programme flow

Audit date: 2026-12-31, against `origin/main` as amended by PR #86
(focus model) and this audit's companion amendment commit `3504419`
(programme-sets-everything). Classes:

- **(A) Essential** — the user must supply it (owner rule: level + goal +
  programme selection).
- **(B) Programme-set** — should be fixed by the programme definition;
  offering it as a user option contradicts the model.
- **(C) Safety** — a legit user constraint that survives scrutiny.

## Count table

| Class | Count | Notes |
|---|---|---|
| (A) Essential inputs remaining in wizard | 4 | programme selection, distance goal, level, event date (goal-adjacent) |
| (B) Programme-set / removed this slice | 13 | listed below; all removed from wizard in `3504419` |
| (B) Programme-set, still present elsewhere | 2 | adaptive on/off + per-exercise opt-outs (settings) → proposed follow-up #87 |
| (C) Safety constraints honoured when present | 2 | explicit session cap, available-days clamp (never offered in wizard now) |

## Wizard choices audited

| Choice | Where asked | Evidence | Class | Disposition |
|---|---|---|---|---|
| Programme family (catalogue selection) | Programmes browse → family card | `programme_screen.dart` browse; wizard `widget.family` | A | Keep — this *is* the programme selection |
| Distance goal (Base/5K/10K/HM/Marathon) | Wizard goal section | `programme_wizard_sheet.dart` distance chips (`wizard-distance-*`) | A | Keep — the goal |
| Level (Beginner/Intermediate/Advanced) | Wizard experience section | `wizard-level-*` chips; history-suggested default | A | Keep — the level (prefill is a default, user-confirmed) |
| Event date (optional) | Wizard date row | `wizard-event-date`, `_pickEventDate` | A | Keep — part of defining the goal; sets plan length |
| Goal type / focus (Gym/Running/Both) | Wizard goal chips | was `wizard-goal-*` | B | **Removed** (`3504419`); derived from family kind for catalogue filtering only |
| Maintenance lifts toggle | Wizard run options | was `wizard-maintenance-lifts` (#84) | B | **Removed**; contents fixed by family definition in generator |
| Fixed lifts text for 80/20 | Wizard run options | was `wizard-maintenance-lifts-fixed` (#85) | B | **Removed**; replaced by focus-contents line from actual plan |
| Days per week picker | Wizard setup | was `wizard-days-*` | B | **Removed**; generator places sessions on programme-defined days |
| Available days grid | More options panel | was `wizard-available-*` | B | **Removed**; generator uses full week + its own placement |
| Long/key day picker | More options panel | was `wizard-long-*` | B | **Removed**; generator picks long day |
| Preferred strength days | More options panel | was `wizard-strength-*` | B | **Removed**; generator picks strength days |
| Weekly run km entry | More options panel | was `wizard-weekly-km` field | B | **Removed**; ramp starts at goal table (no fitness clamp input) |
| Lift days entry | More options panel | was `wizard-lift-days-field` | B | **Removed** |
| Recent race time/distance | More options panel | was `wizard-race-*` fields | B | **Removed**; pace targets use generator defaults (no user race input) |
| Equipment tier | More options panel | was `wizard-equipment-*` | B | **Removed**; generator default (full gym) |
| Max session minutes | More options panel | was `wizard-max-*` | B→C | **Removed from wizard**; generator default 75 honoured, and an explicit imported cap still wins over goal ceilings (safety behaviour retained in code, not offered) |
| Start date picker | More options panel | was `wizard-start-date` | B | **Removed**; plan starts today (event date still sets length) |

## Programme-adjacent settings outside the wizard

| Choice | Where | Evidence | Class | Recommendation |
|---|---|---|---|---|
| Adaptive progression on/off | Settings (`progression_state.dart:4,11`, UI toggle in settings) | `adaptiveOn` gates legacy RunningBlock adaptation and programme adjustments | B (for programme users) | Follow-up #87: programme-active adaptation follows the programme; legacy toggle only for non-programme block |
| Per-exercise adaptive opt-outs | Settings → per-exercise (`progression_state.dart:5,17-17`) | `adaptiveOptOut` drops exercises from adaptation | B | Follow-up #87: remove for programme contents (silent session dropping contradicts fixed contents) |
| Catalogue goal filter chips (browse) | Programmes browse (`programme_screen.dart` `_goalFilter`) | Lists/filter only; selection still ends in a family | A (navigation aid) | Keep — it filters the catalogue, it does not amend a programme |

## Generator-side fields now unreachable from wizard UI

These `ProgrammeSetup` fields remain in the model (imported/legacy setups
may carry them) but no wizard input sets them any more:
`currentWeeklyRunKm` (0 → table start), `recentRaceTimeSec/DistanceKm`
(null → default paces), `availableWeekdays` (all 7),
`preferredLongDay`/`preferredStrengthDays` (empty), `maxSessionMinutes`
(75 default), `equipment` (fullGym), `startDate` (today),
`currentRunDaysPerWeek`/`currentLiftDaysPerWeek` (0). Class: **dead inputs,
programme-set defaults apply**. Removing the fields outright is a possible
later cleanup slice; keeping them preserves imported-setup compatibility.

## Target-state wizard spec

One screen, top to bottom:

1. Programme name + one-line definition summary (from catalogue).
2. **Goal**: distance chips (Base / 5K / 10K / Half marathon / Marathon) —
   running/hybrid families; gym families skip this section.
3. **Level**: Beginner / Intermediate / Advanced chips (history-suggested
   default selected).
4. **Event date** (optional): date row + clear.
5. Contents line for Both/hybrid-definition families:
   `{n} lifts per week` (fixed by the programme definition).
6. **Preview plan** button → generated preview (phases, weeks, sessions,
   growth line, warnings) → **Start plan**.

Nothing else. If a control is not on this list, it does not belong in the
wizard.

## Safety survivors (class C, retained in code, not offered in UI)

- Explicit `maxSessionMinutes` from imported setups still caps sessions
  (long-run goal ceilings yield to it) — `programme_generator.dart`
  session-cap logic.
- Available-days clamps still run inside the generator (full week now, so
  they no longer reduce anything for wizard-generated plans) and warn when
  they do — retained for imported/legacy setups.
- Adaptive opt-outs during an active programme: **not** retained as a
  safety valve in the target state — see #87 proposal (pain/injury is
  FR-RUN-08/#69's flag, a programme input, not a content toggle).
