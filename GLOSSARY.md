# GymMane glossary

The words this codebase uses for its own concepts. Terms here have one meaning;
if code disagrees with a term, the code is what should change.

## Training

**Training log** — everything the app knows the user did, addressed by day.
There is one training log. It is answered by the repository (`TrainingLog`), not
by a store.

**Training profile** — the disciplines and the aim the user chose. It decides
what the app leads with; it never decides what can be recorded.

**Discipline** — one of lifting, running or cycling: what the user says they do.
Disciplines decide which surfaces and progression engines exist. Not the same
as an **activity**, which is something that happened.

**Aim** — build strength, build distance, both, or general health. It decides
what Home leads with and what the weekly measure is.

**Activity** — one thing the user did. It has a **kind**, a **payload**, and the
fields every activity shares: a start, a duration, a name, a note, and heart
rate when recorded. It is identified by its kind and start, not by a stored id:
`strength:<startMs>` or `cardio:<startMs>`.

**Strength activity** — an activity whose kind is strength. It carries volume
and muscle load, and contributes to tonnage and set counts. A mixed session and
an empty session are strength.

**Cardio activity** — an activity whose kind is cardio: a recorded run or ride,
or a gym session whose every exercise is cardio. It contributes distance when
its payload carries it, and never contributes sets or volume.

**Kind** — strength or cardio. Derived once: a run is cardio by type; a gym
session is cardio when all of its exercises are cardio, strength otherwise
(including an empty session and a mixed one).

**Payload** — the stored record behind an activity. Its shape decides what
detail is available; the activity's kind decides which metrics count. A
cardio-classified gym session keeps a set-shaped payload and may contribute
distance from its set `km`, but never sets or volume. Summaries read the
adapter, never payload fields directly.

**Metric** — a number a summary may total from activities. Its scope is shared,
strength-only or cardio-only; its canonical unit is seconds, metres, kilograms,
count or bpm. A metric that no activity in the range supplies is absent, not
zero.

**Shared metric** — a metric that means the same thing for both kinds: duration,
activity count, trained days, and average and max heart rate as fields.
**Volume** and **sets** are strength's own; **distance** is cardio's own. Zone
time is not a metric.

**Activity count** — the number of activities in a range; each activity counts
once, whichever kind.

**Trained day** — a day with at least one activity of either kind. Two
activities on one day are one trained day.

**Target** — the reps and load a routine prescribes for an exercise right now.
The adaptive engine advances it; the session shows it.

**Rep ceiling** — the target's reps plus two. Hitting it on every working set
advances the load and returns the reps to the target's base.

**Progression step** — the load increment the app uses when a target advances
(the configured weight step).

**Stall** — two consecutive saved sessions for the same routine and exercise in
which a prescribed set missed the target reps. A third miss deloads.

**Deload** — a target load reduced by a tenth, rounded to the progression step.

**Running block** — four weeks of weekly running distance: three building weeks
and a down week.

**Weekly running target** — the distance a week aims for. A week that falls
short holds the target instead of raising it.

**Load** — a single number for how hard training was, comparable across kinds:
an activity's minutes weighted by intensity (the fraction of heart-rate
reserve when an average heart rate was recorded, a stated default of 0.7 when
none was). Volume stays strength's and distance cardio's; load is derived in
the log seam from logged activities, never a summary metric, and is an
estimate, not medical advice.

**Fitness (CTL)** — the 42-day exponentially weighted average of daily load:
the chronic training load.

**Fatigue (ATL)** — the 7-day exponentially weighted average of daily load:
the acute training load.

**Form (TSB)** — fitness minus fatigue, each as of the previous day. Positive
is fresh, negative is carrying fatigue.

**Load spike** — fatigue more than 1.3× fitness after at least 28 days of
series. A flag, not a diagnosis.

**Stale week** — a week with no load at all after training has been logged.
Fitness decays while nothing is trained.

**Injury back-off** — a user-flagged injury (the load card's flag, or the
calendar's Injury day off) that scales adaptive run targets: 50% in week one,
70% in week two, 85% in week three, then restored. Strength targets are not
cut. A week met at the cut target counts as met.

**Moving time** — the duration of a recorded cardio activity, excluding pauses
and restore gaps. An activity's duration is this for a run or ride and the
whole session otherwise; elapsed time belongs to the cardio payload alone. A
cardio-classified gym session has no moving/elapsed split, so its whole-session
duration stands.

**Restore gap** — the interval between a checkpoint's last timestamp and the
first fix after a restored run resumes. It is neither pause time nor moving
time, and it counts toward neither elapsed nor moving time.

**Day key** — the local calendar day an activity belongs to, derived from its
start. One rule for both kinds.

**Heart rate** — average and max belong to every activity; samples and zone time
belong to the cardio payload. Zone time is never a summary metric.

## Programmes and sessions

**Routine** — a reusable strength workout: an ordered list of exercises with planned sets and rest. A **Programmed session** can start from a routine; the routine is not the scheduled slot itself.

**Weekly plan** — the repeating weekday assignments of routines (`weeklyPlan` plus extras) the app currently schedules. Not a multi-week **Programme**.

**Programmed session** — a planned unit of training in a **Programme**: either a **Run session** or a strength **Routine** scheduled on a day. It is what the plan says to do, not an **Activity** (what happened).
_Avoid_: Session alone, workout (ambiguous with Gym session/Logged session)

**Run session** — a **Programmed session** whose work is running: a purpose, a structured sequence of steps and an intensity target (heart-rate zone, pace, effort or race-pace name). Distinct from a **Run** (the recorded activity) and from `RunType` (the recorded run's coarse category).
_Avoid_: Run (for the plan unit), workout type

**Programme** — a multi-week schedule of **Programmed sessions** (run sessions and strength routines) organised into **Phases**, anchored to a race or base block. Distinct from the **Weekly plan** and from the adaptive **Running block** (a four-week weekly-distance target).
_Avoid_: Plan, block (for a training phase)

**Phase** — a multi-week stage within a **Programme** (for example base, build, peak, taper). Use "phase" rather than "block", which is reserved for a **Running block** in this codebase.
_Avoid_: Block, mesocycle

## Gym store

**Logged session** (`LoggedSession`) — the gym store's own record of a workout,
with exercises, sets and reps. Its `date` is the end of the session; the day it
belongs to is that date minus its duration. Unchanged by the runs feature.

**Gym session** — a `LoggedSession`, as the training log sees it: the record
behind a strength activity (or a cardio one, when every exercise is cardio).

## Runs

**Run** (`RunSession`) — a recorded run or ride: route, splits, laps, heart-rate
samples and zone time. Stored as one JSON file per run.

**Run summary** (`RunSummary`) — the index row for a run: id, start, sport,
type, name, distance, moving time, average heart rate. What the training log
holds in memory; the full run is loaded only when its detail screen opens.

**Run store** (`RunStore`) — the files behind runs: `<id>.json` per run, a
rebuildable `index.json`, and `checkpoint.json` for a live run. Not a training
log: it answers “what runs exist”, not “what did I do on this day”.
