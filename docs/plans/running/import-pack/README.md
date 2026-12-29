# Runner strength and running sessions — import pack

`runner-sessions.json` is one file for the app's **Settings → Data → Import
routines** screen. It brings in three strength sessions (Runner S&C) and four
running sessions you can pick on the run start sheet.

## What is in it

**Strength (2–3 sessions a week, not on the day before a key run)**
- *Runner Strength A · Hinge & Single Leg* — Romanian deadlift, front-foot
  elevated split squat, hip thrust, Nordic curl, straight-knee calf raise, plank.
- *Runner Strength B · Power & Control* — low-volume drop jumps, step-ups, single-leg
  hinge, adductor side plank, lateral band walk, dead bug.
- *Runner Core & Calves* — glute bridge, clamshell, bent-knee calf raise, side
  plank, dead bug.

**Running (pick one quality session, plus easy days around it)**
- *Tempo 20 min* — 10 min warm-up, 20 min threshold, 10 min cool-down.
- *Cruise intervals 4 × 6 min* — threshold blocks with 1 min jog recoveries.
- *VO2 intervals 5 × 4 min* — 4 min at interval effort with 2 min easy. (A 5 × 1000 m version is the same session outdoors; the time version is what a treadmill can run.)
- *Easy with strides* — 30 min easy, 6 × 20 s strides with 80 s easy between.

Zones 1–5 are the app's heart-rate zones, so set max and resting HR in
Settings → Training → Heart rate first. Only the quality reps carry a zone;
recoveries and strides are by feel, because heart rate lags a short jog. The
sessions are time or distance based; they do not embed paces. Each template
also carries a session purpose, notes and a race-pace label on the work steps
(threshold, intervals, strides) so the session library can describe it.

## Where it comes from

The sessions are structured from published evidence and coaching, not invented:

- **Two to three strength sessions a week improve running economy and time-trial
  performance** in middle- and long-distance runners; heavy loads and a
  combination of methods work best, with no harm to VO2max or body composition.
  Blagrove et al., *Sports Medicine* 2018 (systematic review, 24 studies);
  the 2022 heavy-resistance vs plyometric meta-analysis in *Sports Medicine –
  Open* (≥90% 1RM slightly better than plyometrics alone); the 2024 meta-analysis
  in *Sports Medicine* (PMC11258194: high-load and combined methods improved
  performance).
- **Plyometrics work best combined with resistance training** and at low volume,
  1–3 times a week. The 2023 plyometric jump-training meta-analysis in *Kinesiology* 55(2), and
  Balsalobre-Fernández et al. 2016 (2–4 lower-body lifts plus up to 200 jumps,
  2–3 times a week).
- **Exercise selection** follows runner strength-and-conditioning guidance:
  single-leg work, the posterior chain, calves in both knee positions (the
  soleus matters at running speed), adductors and trunk control.
- **The running sessions follow Jack Daniels' intensities**: T-pace tempo
  (~1 hour race effort), cruise intervals (4 × 5–6 min at T with short jogs),
  5 × 1000 m at I-pace with equal jog recovery, and short R-pace strides.

## Starter programme fixture

`starter-programme.json` is a self-contained original four-week sample for the
programme importer: two maintenance strength routines, three run sessions
(easy + strides, tempo, long run) and a Base → Base → Build → Recovery
programme with three runs and two lifts per week. It carries its own source
and licence metadata; it is not a copy of any coach's paid plan.

## How to import

1. Send `runner-sessions.json` to the phone (email, Drive, a cable).
2. Open the app → **Settings → Data → Import routines**, choose the file.
3. The three routines land in a `Runner S&C` folder with no week scheduled —
   place them yourself. The four sessions appear in the run start sheet under
   **Intervals**.

## Cautions

- This is general training information, not medical advice. If an injury is
  active, get it assessed first.
- Heavy lifts at 3 × 6 should leave 1–3 reps in reserve (RPE 7–8). Add load only
  when the last set feels easy two sessions running.
- Keep at least 48 hours between the two heavy sessions and do not put one the
  day before a key run or race.
- Start plyometrics at the low volume written here; add jumps before adding load.
- The intervals are intensity templates. Set paces from a recent race (Daniels'
  VDOT tables) or run them by effort: T = comfortably hard, I = hard but even,
  R = fast and relaxed.

Sources are the systematic reviews and coaching material above; the pack is
original structure, not copied text.
