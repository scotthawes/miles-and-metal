# Soleus — gap audit (2026-12-31)

Line-by-line re-audit of [user-stories.md](user-stories.md),
[user-stories-runners.md](user-stories-runners.md) and
[requirements-runners.md](requirements-runners.md) against current code
(main @ `05cfb7e` + the programme-UX slice in PR #76, unmerged at audit
time) and the December device session (SM-A127F via pve1 host adb).

**Stricter tag standard** (owner counterexample: programmes claimed shipped
whileToday showed no programme context and no visible schedule):

- **verified-shipped** — code path exists *and* is user-visible/reachable
  in ≤2 taps from the relevant surface, with test coverage.
- **partial-device** — code shipped and tested host-side; the on-device
  pass for that exact flow is outstanding.
- **partial-UX-hidden** — code exists but is not discoverable/visible where
  the user needs it (>2 taps, no entry point, or context missing).
- **missing** — no code path exists.
- **by-design** — deliberately absent (privacy/offline model).

Severity: **blocks-goal** (segment cannot reach its goal), **hinders**
(works but poorly), **nice-to-have**.

## Programme visibility gaps (the owner counterexample, resolved by #76)

Pre-#76 diagnosis, verified in code: the wizard/generator were complete
(`lib/screens/programme_wizard_sheet.dart`, `programme_generator.dart`),
but `ProgrammeTodayCard` returned `SizedBox.shrink()` whenever no programme
was active for today (`programme_today_card.dart` pre-#76 line 28), and
when active showed only name + "Week N" + phase + today's slots — no week
total, no goal, no event countdown, no upcoming sessions. The planned
schedule existed only as Programmes → View schedule → editor
(`programme_screen.dart:203-205`). Signup entry points existed only inside
the programmes browse flow (`programme_screen.dart:776-782`) and routines
screen — nothing on Today. PR #76 (unmerged at audit time) fixes exactly
this: signup CTA in the no-programme state, week-of-total/goal/event/
next-3-sessions on the card. Tags below mark P-stories accordingly.

## Story audit — user-stories.md

| Story | New tag | Evidence | Gap / severity | Tracker |
|---|---|---|---|---|
| US-R1 GPS run start/live | partial-device | Recorder + live screen shipped/tested; screen-lock acceptance is #3 | hinders (core works; pocket-run trust unproven) | #3 |
| US-R2 cues/auto-pause/resume | partial-device | Cue tests + restore tests green; real run outstanding | hinders | #3 (blocks #6) |
| US-R3 BLE strap + HC fallback | partial-device | State machine + fallback tested; no real-strap pass yet | hinders | #4 |
| US-R4 strength logging/rest timer | verified-shipped | Device-verified this session: session logged end-to-end (settings, completion summary) | — | — |
| US-S1 sleep card/averages | partial-device | Attribution/DST tests green; HC device pass outstanding | hinders | #11 |
| US-S2 sleep/energy ratings | verified-shipped | Rating flow used in device session completion screen | — | — |
| US-V1 run detail (route/splits/HR/elevation) | verified-shipped | Code + widget tests; day-sheet rows are custom-painted (a11y-invisible) but visually tappable | hinders (automation only) | #8 (render timing only) |
| US-V2 unified history/progress | verified-shipped | Device: History/Progress render restored mixed data correctly | — | — |
| US-V3 progress photos/measures | verified-shipped | Tolerant parsing + backup round-trips tested | — | — |
| US-V4 10 km render <100 ms | partial-device | Simplification shipped/tested; timing measurement needs hardware | nice-to-have | #8 |
| US-P1 pick/tailor/start programme | **partial-UX-hidden** (pre-#76) | Wizard+generator complete; no Today entry point, card vanished with no programme | **blocks-goal** for a new user | fixed by #76 (pending merge) |
| US-P2 Today shows programme sessions | **partial-UX-hidden** (pre-#76) | Card existed but thin: no week total/goal/event/next sessions; invisible entirely when inactive/future | **blocks-goal** | fixed by #76 (pending merge) |
| US-P3 adaptive progression visible | verified-shipped | Adaptation notes on programme screen (`programme_screen.dart:255+`) | — | — |
| US-P4 structured intervals | verified-shipped | Runner incl. overshoot carry (#55) tested | — | — |
| US-E1 GPX/FIT export | partial-device | Decode-level tests green; opening in an external viewer on device not done | hinders | #10 |
| US-E2 CSV export | verified-shipped | Export tests; format pinned | — | — |
| US-E3 HC write-back visible to other apps | partial-device | Code + mock-channel tests; HC device pass outstanding | hinders | #10 |
| US-E4 Strava upload | by-design | No INTERNET permission (manifest); README stance | blocks-goal only if privacy model changes | — (decision, not a bug) |
| US-D1 import other apps (CSV/FitNotes/…) | partial-device | Parsers tested host-side; on-device picker selection not driven to completion (DocumentsUI automation limit) | hinders | #54 device pass |
| US-D2 ZIP backup/restore | partial-device | Round-trip/rollback tests; on-device restore not driven | hinders | #54 device pass |
| US-D3 GPX/TCX import | partial-device | #66 shipped + host tests; **device check 2026-12-31 found no imported run in store** after owner-reported manual import (5 restored runs, all `source:gps`) — import not evidenced on device | hinders | #64 (device pass) |
| US-X1 home-screen widget | partial-device | 5 providers registered (`dumpsys appwidget`); launcher placement/render not run | hinders | device pass |
| US-X2 interrupted-session resume | verified-shipped | Checkpoint/restore tests; session completion device-verified | — | — |
| US-X3 permissions/onboarding | partial (human) | Onboarding + in-context prompts shipped; ticket's human review outstanding | hinders | #12 (blocked) |

## Story audit — user-stories-runners.md

Runner-segment stories inherit the audits above (US-5K1≈US-R1/R2,
US-10K4≈US-R3, US-HM2/US-M2≈US-P1/P2/P3) with these segment-specific deltas:

| Story | New tag | Evidence | Gap / severity | Tracker |
|---|---|---|---|---|
| US-5K1 walk/run start + cues | partial-device | Intervals+cues tested; device run outstanding | hinders | #3/#6 |
| US-5K2 structured starter plan | partial-UX-hidden → fixed by #76 | Generator shipped; signup undiscoverable from Today pre-#76 | blocks-goal | #76 |
| US-5K3 best 5k/mile | missing | No best-effort computation in `lib/` | should-have for segment | #67 |
| US-5K4 saved run + GPX share | verified-shipped | Detail + export tested | — | — |
| US-10K1 tempo/threshold band+cues | verified-shipped | Band-edge fix (#55) + cue tests | — | — |
| US-10K2 best 5k/10k | missing | as US-5K3 | hinders | #67 |
| US-10K3 predicted finish time | missing | No predictor in `lib/` | hinders | #68 |
| US-HM1 phased plan + taper + week view | partial-UX-hidden → fixed by #76 | Generator phases/taper shipped; schedule was editor-only pre-#76 | blocks-goal | #76 |
| US-HM2 adjust on miss/complete; injury | partial (adjust shipped; injury missing) | Adaptive + opt-out shipped; no injury state | hinders | #69 slice 2 |
| US-HM3 load/freshness signal | missing | No load model in `lib/` | hinders | #69 slice 1 |
| US-HM4 fueling checkpoints | partial | Nutrition/supplement reminders (beta); no in-run fuel cues | hinders | unvalidated — no issue yet |
| US-M1 marathon-pace intervals | verified-shipped | StepTarget pace bands + cues tested | — | — |
| US-M2 peak→taper structure | partial-UX-hidden → fixed by #76 | as US-HM1 | blocks-goal | #76 |
| US-M3 shoe mileage | missing | No shoe/gear model | nice-to-have | #70 |
| US-M4 marathon/HM PBs + load trend | missing | as US-5K3/US-HM3 | hinders | #67/#69 |

## Requirement audit — requirements-runners.md (FR-RUN-*)

Verified-shipped (unchanged): FR-RUN-01/02/03/04/05/07/09/10/11/12/14 —
generator factors, cutbacks, taper, long-run share, adaptive adjustment,
rest days, pace/splits/zones/elevation all have code + tests at the cited
file:line. FR-RUN-18/19 remain partial (sleep device pass #11; in-run fuel
cues missing under FR-RUN-19's second clause). FR-RUN-21 remains partial
(goal distance + recent pace exist; explicit target-time goal field does not).

| FR | New tag | Gap / severity | Tracker |
|---|---|---|---|
| FR-RUN-06 walk→run progression model | partial (UX-hidden element added by #76 signup) | No week-by-week walk:run ramp in generator — hinders 5k segment | new issue (below) |
| FR-RUN-08 injury-aware adjustment | missing | hinders HM/marathon | #69 |
| FR-RUN-13 cadence | partial | could (all segments) | #77 — field, GPX/TCX import, manual entry, detail/history/split display and GPX/FIT/CSV export shipped; live cadence sensors not modelled |
| FR-RUN-15 best efforts | missing | blocks-goal (defining metric for 10k/HM/M) | #67 |
| FR-RUN-16 VO2max estimate | missing | could; model choice undecided (Open Q3) | none — decision first |
| FR-RUN-17 training load | missing | hinders (HM/marathon must) | #69 |
| FR-RUN-20 shoe mileage | missing | nice-to-have | #70 |
| FR-RUN-22 goal-pace calculator | missing | hinders | #68 |
| FR-RUN-23 race predictor | missing | hinders | #68 |
| FR-RUN-24 race-day pacing plan | missing | nice-to-have; depends on #68 output shape | #68 (follow-on) |

## Discoverability gaps (code exists, >2 taps or no entry point)

1. **Programme signup** — pre-#76: invisible from Today; only via
   Routines→Programmes or after opening Programmes. **Blocks-goal** for the
   owner counterexample. Fixed by #76 (CTA on Today) once merged.
2. **Planned schedule** — pre-#76: Programmes → View schedule → editor
   (3 levels, editor-shaped). #76 puts next-3 on Today + caret path.
3. **GPX/TCX import** — Settings → Data & backup → Bring your workouts →
   Choose file (3 taps, but the row doesn't mention GPX/TCX by name; the
   sheet copy lists CSV-era apps only, `programmeEmpty`-adjacent copy at
   `settings_screen.dart` import sheet). Hinders; copy fix is a small
   follow-up, not filed as a code change here.
4. **Run list/detail from Progress** — reachable, but day-sheet session rows
   are custom-painted without accessibility text (device automation could
   not drive them; a sighted user can). Hinders (automation/a11y).

## Device-pass gaps (current evidence)

Consolidated from the December device session (see chief report):
picker file-selection (all #54 flows), share sheet, widget placement,
audio cue isolation, notification prompt/tap/DST, video playback, in-app
settings deep-link tap (intent-level PASS only), GPX/TCX on-device pick
(**not evidenced** in store data), GPS screen-lock/kill-resume walk (#3),
strap pass (#4), 10 km render timing (#8), external-consumer opening +
Health Connect pass (#10), sleep device pass (#11). App launch, session
logging, onboarding, History/Progress rendering, and widget provider
registration are device-verified.

## New issues filed by this audit

- Cadence (FR-RUN-13) — no cadence field anywhere in
  `RunSession`/recorder; sensors/watch sources not modelled. Filed as #77
  (needs-triage) as the only clearly-missing *measurement* gap not already
  tracked. (VO2max, FR-RUN-16, deliberately not filed: model choice is an
  open owner question first.) **Update:** #77 shipped the field, GPX/TCX
  import parsing, manual entry, display and GPX/FIT/CSV export; a live
  cadence sensor remains unmodelled.
