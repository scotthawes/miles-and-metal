# Soleus — runner user stories v2

Segmented runner stories for Soleus, companion to
[user-stories.md](user-stories.md) (which remains the general inventory;
IDs like US-R1/US-D3 refer to it). Testable requirements derived from
these stories live in [requirements-runners.md](requirements-runners.md).

Tags follow the main document: **shipped** (implemented + tested/working
code path), **partial** (code exists, device pass or slice outstanding),
**missing** (no code path today). Expectations drawn from runner-platform
norms (Strava/Garmin-class apps) are marked **[inferred]** where they are
owner hypotheses to validate, not evidenced requests; everything else is
tied to code or tracker evidence.

Verified absences (searched `lib/`, 2026-12-31): no personal-best/best-effort
computation, no training-load model (CTL/ATL/TSB-style), no shoe/gear
tracking, no explicit injury/return-from-injury state. (Race-time
prediction and a goal-pace calculator shipped with #68; the `RacePace`
enum remains labels only.)

## Shared runner expectations (all segments)

| Expectation | Tag | Evidence |
|---|---|---|
| Start a run in a couple of taps; GPS lock state visible | partial | Recorder state machine + live screen shipped; on-device acceptance outstanding (#3) |
| GPS accuracy handling (bad fixes rejected, gaps not invented) | shipped | `lib/runs/recorder/distance.dart:41-42` accuracy gate; gap handling in `run_recorder.dart` |
| Splits, laps, audio cues without looking at the phone | partial | Cue engine shipped + tested; real-run pass outstanding (#6 blocked by #3) |
| Runs beside strength work in history/week views | shipped | `TrainingLog` integration (US-V2), programme schedule/Today (US-P2) |
| Works fully offline; no account; data exportable | shipped | No `INTERNET` permission (manifest), README privacy stance; GPX/FIT/CSV export (US-E1/E2) |
| Import history from other apps | shipped | CSV/FitNotes/OpenGym import (US-D1); GPX/TCX import (#66, US-D3) |
| Personal bests / best efforts per distance | **shipped** | `lib/runs/analysis/best_efforts.dart`; kept on the run summary, shown in run detail + list |
| Race predictor / pace calculator | **shipped** | `lib/runs/analysis/race_prediction.dart` (Riegel predictions + goal pace), Race pace screen from the Runs list; `RacePace` remains an enum of labels |
| Training load / fitness-freshness model | **missing** | No CTL/ATL/TSB-style code; nearest signals are sleep card + readiness ratings (US-S1/S2) |
| Shoe/gear mileage | **missing** | No shoe/gear tracking in `lib/` |
| Injury-aware plan adjustment | **missing** (adjacent: adaptive opt-out, below) | No injury state in programmes/progression code |

---

## (a) 5k — couch-to-5k beginners and casual 5k runners

**Persona sketch.** Little or no recent running; goal is a first continuous
5k or a comfortable parkrun. Phone in pocket or armband, often walking
intervals. Likely frustrations with big platforms **[inferred]**: feed/social
noise, paywalled plans, account walls, and stats dumps that punish slow
paces.

**Expected checklist (runner POV).** Fast start with obvious walk/run
structure [evidenced-module: intervals US-P4]; forgiving pace display that
doesn't shame walk breaks [inferred — validate]; audio cues so they can stop
checking the phone [evidenced: cue engine]; a plan that progresses gently
walk→run [evidenced-module: programme generator]; no account, works offline
[Evidenced: US-E4 design]; a PB to chase later [shipped, shared table].

### Stories

- **US-5K1 (partial, = US-R1/R2).** As a beginner, I want to start a walk/run
  session in seconds and hear when to run/walk, so I don't have to watch the
  clock — AC: interval steps advance on time/distance incl. sparse ticks
  (`interval_runner.dart`, overshoot carried); cues tested; device pass
  outstanding (#3/#6).
- **US-5K2 (partial-UX-hidden, = US-P1; fixed by #76 pending merge).** As a beginner, I want a structured starter
  plan that builds gradually, so week 1 feels doable — AC: programme
  generator produces phased weeks (`programme_generator.dart`), Today shows
  the next session (US-P2).
- **US-5K3 (shipped).** As a casual 5k runner, I want my best 5k (and best
  mile) kept automatically, so I can see improvement — AC: best efforts are
  computed per run (`best_efforts.dart`), stored on the run summary, and the
  fastest per distance is shown as a personal best in the run list (#67).
- **US-5K4 (shipped).** As a beginner, I want my run saved with route, splits
  and a shareable GPX, so progress is mine to keep — AC: US-V1/US-E1.

## (b) 10k — improvers chasing a first 10k or a PB

**Persona sketch.** Running 2–4×/week for months; wants tempo/threshold
work and measurable progress. Frustrations **[inferred]**: watch-app lock-in,
paywalled training-load charts, PBs buried in feeds.

**Expected checklist.** Threshold/interval sessions with target bands and
breach alerts [evidenced: zones `bandFor`, cue engine]; PB tracking
[shipped]; race predictor to set a realistic goal [shipped: Race pace
screen, #68]; weekly volume
trend [evidenced-module: weekly distance in progress, US-V2]; HR zones from
max/resting HR [evidenced: `zones.dart` Karvonen]; export to coach/platform
[evidenced: GPX/FIT].

### Stories

- **US-10K1 (shipped).** As an improver, I want tempo/threshold sessions with
  a target HR band and an alert when I drift out for 20 s, so quality days
  stay quality — AC: band edges classify into their own zone
  (`zones.dart:56-63` post-fix), cue debounce tested.
- **US-10K2 (shipped).** As an improver, I want best 5k/10k times kept
  automatically from my runs, so "am I faster?" is answered at a glance —
  AC: fastest 5k/10k across all runs head the run list as personal bests,
  and the run detail marks which of its efforts are personal bests (#67).
- **US-10K3 (shipped, #68).** As an improver, I want a predicted finish time from
  recent training to pick a goal race pace — AC: the Race pace screen
  (from the Runs list) predicts 5k/10k/half/marathon finish times with
  Riegel (exponent 1.06) from the recent run closest in distance to each
  target (90-day window, stated estimate range, basis run shown), and a
  goal-pace calculator turns a distance + target time into per-km and
  per-mile pace (`race_prediction.dart`, `test/run_race_prediction_test.dart`).
- **US-10K4 (partial, = US-R3).** As an improver, I want strap HR live and
  backfilled from Health Connect when I forget the strap — AC: state machine
  + fallback tested; real-strap pass outstanding (#4).

## (c) Half-marathon — race builders following a plan

**Persona sketch.** 8–16 week build, long run is the anchor session, wants
phase structure (base/build/peak/taper) and race-week readiness.
Frustrations **[inferred]**: plans that don't adapt after missed days,
no taper visibility, load spikes, panic after one bad week.

**Expected checklist.** Phased plan with long run progression [evidenced:
generator phases + run volume], taper weeks [evidenced:
`programme_generator.dart:622-665` taper phases & volume factors], week
view of what's done/ahead [evidenced: schedule/Today], adaptation after
missed/completed sessions [evidenced-module: `progression_state.dart`
adaptive volume + per-exercise opt-out], training load [missing],
injury-aware back-off [missing], fueling checkpoints on long runs
[partial: nutrition/supplement reminders exist (beta) — no in-run fuel
cues], export plan/run to coach [evidenced: pack export, GPX/FIT].

### Stories

- **US-HM1 (partial-UX-hidden, = US-P1/P2; fixed by #76 pending merge).** As a half-marathon builder, I want a
  phased plan with a progressing long run and taper weeks, shown as a week
  schedule, so the build is legible at a glance — AC: generator emits
  base/build/peak/taper with taper volume factors
  (`programme_generator.dart:622-665`); Today/schedule integration tested.
- **US-HM2 (partial).** As a builder, I want the plan to adjust when I miss
  or complete sessions (and to opt an exercise/session out) — AC: adaptive
  progression + opt-out shipped (`progression_state.dart:4-17`); *injury-
  specific* adjustment (pain flag → volume cut) is **missing**: no injury
  state exists in programme/progression code. Proposed issue (see Gaps).
- **US-HM3 (missing).** As a builder, I want a simple load/freshness signal
  so a spike or a stale week is visible before race day — AC: none today
  (no CTL/ATL-style model; sleep card US-S1 covers only sleep). Proposed
  issue (see Gaps).
- **US-HM4 (partial).** As a long-runner, I want fueling checkpoints
  (reminders to eat/drink on long runs) — AC: supplement/food reminders
  exist in nutrition (beta, `lib/models/nutrition.dart`); in-run fuel cues
  during recording do not. Gap noted, no issue proposed until validated.

## (d) Marathon — long-distance athletes on structured plans

**Persona sketch.** High-volume, multi-week builds; cares about durability,
taper execution, gear rotation and race-day pacing. Frustrations
**[inferred]**: consumer apps flatten marathon training into generic
"weekly distance", taper is invisible, gear mileage is paywalled elsewhere,
exports lose lap/HR detail.

**Expected checklist.** Long structured plans with peak/taper
[evidenced: generator], MP (marathon-pace) sessions [evidenced-module:
`RacePace.mp` label exists in interval targets], load management
[missing], shoe rotation/mileage [missing], in-run fueling cues [partial,
see US-HM4], race-day pacing export to watch/coach [partial: GPX/FIT
export shipped; no guided race-pace execution beyond interval targets],
rest days explicit in the week [evidenced-module: programme slots leave
non-slot days free — schedule tests], PB tracking [shipped].

### Stories

- **US-M1 (shipped, = US-P4).** As a marathoner, I want marathon-pace and
  long intervals with target bands and cues, so MP feel is trained
  precisely — AC: interval steps carry pace targets + zones
  (`interval_model.dart` StepTarget, `interval_names.dart:26-32`).
- **US-M2 (partial-UX-hidden, = US-HM1; fixed by #76 pending merge).** As a marathoner, I want a peak→taper
  structure with reduced volume late in the plan, so I arrive fresh — AC:
  generator taper phases/volume factors (`programme_generator.dart:622-665`).
- **US-M3 (missing).** As a marathoner, I want shoe mileage tracked so
  rotation/retirement is data-driven — AC: none today (no shoe/gear model
  in `lib/`). Proposed issue (see Gaps), lowest priority of the set.
- **US-M4 (partial).** As a marathoner, I want best marathon/half times and
  a load trend across the build — AC: best marathon/half times shipped
  (#67, `best_efforts.dart`); the load trend remains missing (#69).

## Gap analysis

Missing expectations above, mapped to tracker or proposed as new issues.
Device-pass items (#3, #4, #8, #10, #11, #54 picker pass) gate the
*partial* stories and are not re-listed here.

| Gap | Stories | Tracker |
|---|---|---|
| Best efforts / PBs per distance (5k, 10k, HM, marathon, mile) from recorded/imported runs | US-5K3, US-10K2, US-M4 | #67 shipped (`best_efforts.dart`, summary-persisted) |
| Race predictor / goal-pace calculator from recent runs | US-10K3 | #68 shipped (Riegel over recent runs, goal-pace calculator) |
| Training load / freshness trend (weekly load, spike flag) | US-HM3, US-M4 | **proposed new issue** |
| Injury-aware adjustment (pain/flag → volume back-off in adaptive progression) | US-HM2 | #69 (new, needs-triage; includes load trend) |
| Shoe/gear rotation mileage | US-M3 | #70 (new, needs-triage; lowest priority, validate demand first) |
| In-run fueling cues | US-HM4 | partial today (nutrition reminders exist); no issue proposed until validated with users |

Proposed issues #67–#70 are filed (needs-triage) and linked above; each is
scoped host-side (pure computation over existing `RunSession`/programme
data) with its own red-first tests at implementation time.
