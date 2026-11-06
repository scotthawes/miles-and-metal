# GymMane glossary

The words this codebase uses for its own concepts. Terms here have one meaning;
if code disagrees with a term, the code is what should change.

## Training

**Training log** — everything the app knows the user did, addressed by day: gym
sessions and cardio. The app has one training log. It is answered by the
`TrainingLog` module (`lib/log/`), not by a store.

**Activity entry** — one thing the user did, as the training log sees it.
Sealed into a **strength entry** (a gym session) and a **cardio entry** (a run
or ride). An entry knows its start, its day, and its kind; it does not expose
which store it came from.

**Strength entry** — an activity entry backed by a `LoggedSession`. It carries
sets and volume, and contributes to tonnage, muscle load and set counts.

**Cardio entry** — an activity entry backed by a `RunSummary`. It carries
distance, moving time and heart rate, and contributes to distance, duration and
zones, never to tonnage or sets.

**Kind** — strength or cardio. Derived once, at the seam: a run is cardio by
type, a gym session by its exercises (`isCardio(id)`).

**Day key** — the local calendar day an entry belongs to. Derived from an
entry's start; one rule for both kinds.

## Gym store

**Logged session** (`LoggedSession`) — the gym store's own record of a workout,
with exercises, sets and reps. Its `date` is the end of the session; the day it
belongs to is that date minus its duration. Unchanged by the runs feature.

**Gym session** — a `LoggedSession`, as the training log sees it. Synonymous
with strength entry.

## Runs

**Run** (`RunSession`) — a recorded run or ride: route, splits, laps, heart-rate
samples and zone time. Stored as one JSON file per run.

**Run summary** (`RunSummary`) — the index row for a run: id, start, sport,
type, name, distance, moving time, average heart rate. What the training log
holds in memory; the full run is loaded only when its detail screen opens.

**Run store** (`RunStore`) — the files behind runs: `<id>.json` per run, a
rebuildable `index.json`, and `checkpoint.json` for a live run. Not a training
log: it answers “what runs exist”, not “what did I do on this day”.
