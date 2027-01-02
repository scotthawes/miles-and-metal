# Soleus — runner requirements specification

Testable requirements behind the runner-segment stories in
[user-stories-runners.md](user-stories-runners.md) (US-5K1…, US-10K1…,
US-HM1…, US-M1…), which in turn link to the general inventory in
[user-stories.md](user-stories.md).

Status tags match that document: **shipped** (implemented + tested/working
code path), **partial** (code exists, device pass or slice outstanding),
**missing** (no code path today). Priority: **must** (segment cannot reach
its goal without it), **should** (expected by segment users, workarounds
exist), **could** (delight/validation pending). Items marked
**[inferred]** are owner hypotheses about segment expectations, to validate
before prioritising above *should*.

Evidence was re-verified against `lib/` on 2026-12-31. Key code anchors:
programme generation `lib/runs/programmes/programme_generator.dart`,
zones `lib/runs/analysis/zones.dart`, recorder
`lib/runs/recorder/run_recorder.dart`, adaptive progression
`lib/state/progression_state.dart`, sleep
`lib/services/health_metrics.dart:190-201`.

---

## 1. Progression models

### 1.1 Shared programme skeleton (all running programmes)

Current generator rules (verified, `programme_generator.dart`):

- Week count clamped per family; running plans minimum 4 weeks.
- Phases in order Base → Build → Peak → Taper; split of pre-taper weeks
  40% / 35% / remainder (`_runWeeks`, lines 620-638).
- Volume factors by phase position: Base 0.72→0.90, Build 0.90→1.05,
  Peak 1.05→1.12, Taper 2-week 0.78→0.55 or 1-week 0.65 (lines 652-658).
- Cutback: every 4th pre-taper week (when its phase has >1 week) becomes
  Recovery, deload, factor 0.65 (lines 665-675).
- Gym plans: Accumulation → Intensification → final Deload week (0.5)
  (lines 606-618).
- Long run share of weekly run volume: 35% (36% when no easy roles)
  (`_runShares`, lines 929-962).
- Base weekly km by goal × level table, clamped to 0.6–1.2× the table when
  current weekly km is known, floor 8 km (`_baseWeeklyKm`, lines 964-977):
  5k 18/28/40, 10k 22/35/48, HM 30/48/65, marathon 40/60/80 (beginner/
  intermediate/advanced).
- Session pace targets: per-kind defaults (easy 390, recovery 420,
  threshold 300, VO2max 270, marathon pace 300, long 380 s/km), scaled by
  recent pace vs 300 s/km, clamped 0.75–1.3 (`_paceSec`, lines 979-995).

| ID | Requirement | Priority | Status | Acceptance |
|---|---|---|---|---|
| FR-RUN-01 | Running programmes have explicit Base/Build/Peak/Taper phases with the volume factors above | must | shipped | Generator tests pin phase split + factors (`test/programme_*`) |
| FR-RUN-02 | Every 4th pre-taper week is a Recovery cutback (factor 0.65) when its phase has >1 week | must (HM/marathon), should (5k/10k) | shipped | Generator output for a ≥8-week plan contains Recovery weeks at 4-week marks |
| FR-RUN-03 | Taper lasts 2 weeks for plans ≥9 weeks, 1 week below (factor 0.65) | must (HM/marathon) | shipped | `_runWeeks` lines 622-658; generator tests |
| FR-RUN-04 | Long run is the largest single share (~35%) of weekly run volume | must (HM/marathon), should (10k) | shipped | `_runShares` lines 929-962; generator tests |
| FR-RUN-05 | Weekly volume progression follows phase factors (peak ≈1.12× base table) rather than a fixed % rule | should | shipped | Factors above; **note:** no explicit "≤10% rule" exists anywhere in `lib/` — progression is factor-based, not percentage-capped week-to-week |
| FR-RUN-06 | Walk-run progression for beginners (walk intervals → continuous running) | must (5k) | partial | Interval templates with walk/run steps exist (US-P4); a dedicated couch-to-5k *progression model* (week-by-week walk:run ratio) was not found in the generator — gap, see §5 Q2 |

### 1.2 Adaptive adjustment

| ID | Requirement | Priority | Status | Acceptance |
|---|---|---|---|---|
| FR-RUN-07 | Completing/missing planned sessions adjusts future targets (adaptive progression), visible to the user | must (HM/marathon), should (10k) | shipped | `progression_state.dart` adaptive volume + opt-out (`adaptiveOptOut`, line 5); programme adaptive tests |
| FR-RUN-08 | Injury-aware adjustment: user flags pain/injury → run volume is cut for a defined block, then restored | should (HM/marathon), could (5k/10k) | **missing** | No injury state in programme/progression code (searched). Tracker: #69 (slice 2) |
| FR-RUN-09 | Rest days are explicit: non-scheduled days carry no run target | must (all) | shipped | Programme slots occupy specific weekdays only; schedule/Today tests (US-P2) |

## 2. Metrics per segment

| ID | Requirement | 5k | 10k | HM | Marathon | Status / evidence |
|---|---|---|---|---|---|---|
| FR-RUN-10 | Pace (current + average) and speed for rides, live and in detail | must | must | must | must | shipped — `run_screen.dart`, `paceText` guarded (`run_screen.dart:37-42`) |
| FR-RUN-11 | Splits (1 km auto + manual laps) with per-split pace | must | must | must | must | shipped — `SplitBuilder`, incl. multi-boundary jump interpolation (#55) |
| FR-RUN-12 | HR zones (Karvonen from max/resting), target bands, time-in-zone | should | must | must | must | shipped — `zones.dart`; band-edge fix in #55 |
| FR-RUN-13 | Cadence | could **[inferred]** | could | should **[inferred]** | should **[inferred]** | **missing** — no cadence field in `RunSession`/recorder (searched) |
| FR-RUN-14 | Elevation gain per run | could | should | must | must | shipped — `lib/runs/analysis/elevation.dart` (3 m anchor), shown in detail |
| FR-RUN-15 | Best efforts per standard distance (1k, 1 mi, 5k, 10k, HM, marathon) | must | must | must | must | shipped — `lib/runs/analysis/best_efforts.dart` (splits track with route fallback, kept on the run summary; #67) |
| FR-RUN-16 | VO2max / fitness estimate | could **[inferred]** | should **[inferred]** | should **[inferred]** | could **[inferred]** | **missing** — no estimate model in `lib/`; readiness ratings exist (US-S2) but are self-rated, not physiological. Open Q3 |
| FR-RUN-17 | Training load trend (weekly load, spike flag) | could | should | must | must | **missing** — no load model (searched CTL/ATL/TSB). Tracker: #69 (slice 1) |
| FR-RUN-18 | Sleep + readiness context on Today/Progress | should | should | must | must | partial — sleep card + ratings shipped; device pass outstanding (#11) |
| FR-RUN-19 | Nutrition checkpoints (fuel reminders, supplement schedule) | could | should | must | must | partial — food/supplement logging + reminders shipped (beta); in-run fuel cues missing (US-HM4) |
| FR-RUN-20 | Shoe/gear mileage | could **[inferred]** | could | should | must **[inferred]** | **missing** — no shoe/gear model. Tracker: #70 |

## 3. Performance targets

Goal presets below are **configurable examples, not defaults** — the app
ships no preset times today, and none should become defaults without an
owner decision (Open Q4).

| ID | Requirement | Priority | Status | Acceptance |
|---|---|---|---|---|
| FR-RUN-21 | User can set a goal (finish-only / PB / target time) per programme or race | must (10k/HM/marathon), should (5k) | partial | Programme setup carries goal distance (`RunDistanceGoal`) and recent pace; explicit target-time goal field not found — partial |
| FR-RUN-22 | Goal-pace calculator: distance + target time → per-km/per-mile pace | should (10k/HM/marathon) | shipped | `goalPaceFor` + `parseGoalTimeSec` in `race_prediction.dart`, Race pace screen; #68 |
| FR-RUN-23 | Race predictor from recent best efforts/performance, with stated uncertainty | should (10k/HM/marathon) | shipped | Riegel (exponent 1.06) in `race_prediction.dart`: per target, the eligible run (run sport, ≥1 km, 2:00–25:00/km) from the last 90 days closest in distance is the basis (ties → faster pace, then newer); the estimate range widens with extrapolation — ±2% at the basis distance plus 3% per doubling of the distance ratio, capped at ±20% — and the screen shows range and basis run; #68. Best-effort inputs remain #67's (not shipped), so whole-run performances stand in |
| FR-RUN-24 | Race-day pacing plan (even/negative split targets per km) usable during recording | could **[inferred]** (HM/marathon) | **missing** | Interval targets carry pace bands per step; no race-plan pacing surface found. #68 output shape (per-distance predicted/goal pace) now exists to build on |
| FR-RUN-25 | Example presets (for validation conversations only): sub-25:00 5k, sub-50:00 10k, sub-2:00 HM, sub-4:00 / 3:30 marathon | — (examples) | n/a | Labelled examples; must not ship as defaults (Open Q4) |

## 4. Segment requirement roll-up

- **5k (a):** must — FR-RUN-01/02/06/09/10/15; shipped core is FR-RUN-01,
  02, 09, 10 (via US-5K1/2/4). Gaps: walk-run progression model (FR-RUN-06
  partial), PBs (FR-RUN-15 → #67).
- **10k (b):** must — FR-RUN-01, 12, 15, 21; shipped FR-RUN-12 (US-10K1),
  FR-RUN-22/23 (#68). Gap: PBs (#67).
- **Half-marathon (c):** must — FR-RUN-02/03/04/07/12/14/17/18; shipped
  02/03/04/07/12/14. Gaps: load (#69), injury-aware (#69), PBs (#67).
- **Marathon (d):** must — as HM plus FR-RUN-19/20; shipped plan skeleton
  (FR-RUN-01–04, 07) and predictor/calculator (FR-RUN-22/23, #68). Gaps:
  load/injury (#69), shoes (#70), PBs (#67), fuel cues (unvalidated, US-HM4).

## 5. Non-goals and open questions

**Non-goals (explicit):**

- No account, cloud sync, social feed or Strava/Garmin upload — the app
  holds no INTERNET permission by design (US-E4). Export files (GPX/FIT/CSV)
  are the interoperability surface.
- No medical claims: any future load/predictor output is an estimate with
  stated uncertainty, not training or medical advice (#68/#69 acceptance).
- No default goal times: example presets in §3 are illustrative only.

**Open questions for the owner:**

1. **Predictor model (#68):** resolved — Riegel (exponent 1.06) from the
   recent run closest in distance to each target (90-day window); see
   FR-RUN-23. Revisit best-effort inputs when #67 ships.
2. **5k progression model (FR-RUN-06):** is a dedicated walk→run ratio
   ramp wanted inside the generator, or are generic interval templates
   enough for beginners?
3. **Fitness estimate (FR-RUN-16):** is a VO2max-style estimate in scope at
   all, or is self-rated readiness (already shipped) the intended signal?
4. **Goal defaults (FR-RUN-25):** confirm example presets stay examples —
   no shipped defaults without content review.
5. **Load model (#69):** which score (duration×rating, distance-based, HRSS)
   and what spike threshold warrants a flag? Needs a decision before slice 1.
6. **Shoe tracking value (#70):** validate demand with segment (d) users
   before building; currently **[inferred]** only.
