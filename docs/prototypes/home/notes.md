# Home and Today prototype

Throwaway. Answers wayfinder ticket `06-home-today-layout`:
**what does a hybrid athlete need at a glance first thing, and does the current
strength-first arrangement survive it?**

## Run it

Open `index.html`, or:

```
cd docs/prototypes/home
./rasterise.sh          # node-checks the script, writes shots/*.png
```

Set `CHROME=/path/to/chrome` if the Playwright cache path is missing.

## What is switchable

- `?variant=A|B|C` — three structurally different Todays. The bottom bar cycles
  them; arrow keys work too.
- `?day=strength|run|mixed|rest` — the day state, via the top-right selector.
  This is the fixture switch, not a product control.

| Variant | Today's shape |
| --- | --- |
| A · Today-first | One hero: kicker (done / rest), title, a one-line summary, the shared B strip, and a two-button action row. The kind you did not do is the primary action. |
| B · Peers | Two equal cards, strength and cardio, each with its own state and start button. One kind empty is a normal state, not a missing widget. |
| C · Agenda | A chronological day: done rows with the shared strip collapsed inline, an "add the other kind" row, and tomorrow's plan. Start actions sit inline per kind. |

The week card is shared across variants so the Today question is isolated:
four separate tiles (activities, time, distance, volume), a stacked
time-by-kind bar (one unit, two categories), and a 7-day goal ring.

## Fixtures

Today is **Friday 6 November**. The week is 2–8 November.

- Strength: **Push A**, 18:40, 52 min, 5 exercises, 18 sets, 4.82 t.
- Cardio: **Riverside base**, 07:12, 8.42 km, 47:10 moving (5:36 /km).
- Day states: strength only, run only, both, rest.
- Week totals change with the day state: e.g. mixed is 5 activities, 4h 19m,
  22.80 km, 9.64 t, 2 lift / 3 run, 5/7 goal days.

## What to judge

1. What should lead first thing: what you already did, what you plan to do, or
   a choice between the two kinds?
2. Does the strength-first hero survive? If not, what replaces its single
   "Start workout" button?
3. Where do the two start actions sit, and is one primary? Does the remaining
   kind become the primary action after one is done?
4. What does a rest day look like — pressure to train, or permission not to?
5. Does the week card read as balance rather than a mixed-unit total?
6. Which variant should the Home implementation follow, and what does that say
   about Today's ordering and density?

## Limits

- Plain HTML/CSS, no Flutter, no store, no navigation, no real plan engine.
- One theme (dark), one phone width (390), fixed November fixtures.
- The week totals move with the day state to keep the screen coherent; they are
  not recomputed from a real log.

## Verdict

Recorded 2026-11-07: **variant A (Today-first hero)**. Today leads with what was
done or planned, whichever kind; the remaining kind is primary after one is
done; rest offers two equal optional starts; the week card keeps separate tiles
and a time-by-kind stack. The ticket carries the full resolution.
