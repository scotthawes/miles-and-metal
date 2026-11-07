# GymMane glossary

The words this codebase uses for its own concepts. Terms here have one meaning;
if code disagrees with a term, the code is what should change.

## Training

**Training log** — everything the app knows the user did, addressed by day.
There is one training log. It is answered by the repository (`TrainingLog`), not
by a store.

**Activity** — one thing the user did. It has a **kind**, a **payload**, and the
fields every activity shares: a start, a duration, a name, a note, and heart
rate when recorded. It is identified by its kind and start, not by a stored id:
`strength:<startMs>` or `cardio:<startMs>`.

**Strength activity** — an activity whose payload is a set of exercise sets. It
carries volume and muscle load, and contributes to tonnage and set counts.

**Cardio activity** — an activity whose payload is a route, splits, laps and
heart-rate samples. It carries distance, and contributes to distance and
intensity measures, never to tonnage or sets.

**Kind** — strength or cardio. Derived once: a run is cardio by type; a gym
session is cardio when all of its exercises are cardio, strength otherwise
(including an empty session and a mixed one).

**Payload** — everything that is true only of one kind. The payload is what the
kind's adapter reads; summaries never switch on payload fields directly.

**Shared metric** — a number that means the same thing for both kinds: duration,
session count and heart-rate time. **Volume** is not shared; **distance** is
cardio's own.

**Moving time** — the duration of a cardio activity, excluding pauses. An
activity's duration is this for cardio and the whole session for strength;
elapsed time belongs to the cardio payload alone.

**Day key** — the local calendar day an activity belongs to, derived from its
start. One rule for both kinds.

**Heart rate** — average and max belong to every activity; samples and zone time
belong to the cardio payload.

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
