# Summary component prototype

Throwaway. Answers wayfinder ticket `05-summary-component-api`:
**does one summary component with per-kind adapters fit a strength activity and
a cardio activity, or do they need different density and ordering?**

Hosted in History (sub-shape A), so the month card and the day summary are
judged against the real screen: header, kind filter, calendar, entries.

## Run it

Open `index.html` in a browser, or:

```
cd docs/prototypes/summary
./rasterise.sh          # node-checks the script, writes shots/*.png
```

Rasterising needs a Chrome binary. The script defaults to the Playwright cache;
override with `CHROME=/path/to/chrome`.

## What is switchable

- `?variant=A|B|C` — three structurally different renderings. The floating
  bottom bar cycles them and follows the arrow keys.
- `?kind=all|strength|cardio` — the filter above the month card. It swaps the
  month card's kind-specific slots and hides the other kind's entry.

| Variant | Shape |
| --- | --- |
| A · Shared row | One row template per activity: day tile, kind chip, name, time/meta, right-aligned primary metric. Strength's primary is volume; cardio's is distance. Same ordering and density for both. |
| B · Stat grid | One card shell per activity with a three-cell stat strip. Strength fills time/sets/volume; cardio fills moving/distance/pace. Same shell, different slots. Denser, more scannable. |
| C · Ledger | A timeline with a kind rail and one line per activity; the day total leads. The month card is a hero number with a side stat. Least dense, most "one product". |

## Fixtures

Invented but realistic, not read from the store:

- Strength: **Push A**, 18:40, 52 min, 5 exercises, 18 sets, 4.82 t, average HR
  132, max 158.
- Cardio: **Riverside base**, 07:12, 8.42 km, 47:10 moving (5:36 /km), average
  HR 148, max 171.
- Month: November 2026, 14 activities (6 strength, 8 cardio), 9 trained days,
  11 h 20 m, 41.20 t volume, 62.40 km distance. Day 6 holds both kinds.

## What to judge

1. Does the cardio entry read as a **peer** in the shared row, or does it still
   look like a bolted-on widget?
2. Does the strength entry lose too much by giving up its exercise/sets detail
   to the shared row?
3. Does the month card stay honest in **All** without volume and distance in one
   series, and does it still feel like a summary when the filter changes the
   slots?
4. Does the kind filter make the two kinds read as one product?
5. Which variant should the component API be written against — and is one
   layout enough, or does cardio need different density/ordering?

## Limits

- Not the real widget: plain HTML/CSS, no Flutter, no store, no navigation.
- One theme (dark), one phone width (390), no dynamic type.
- The calendar is a fixed November mock; the kinds are not colour-coded per day
  because the agreed heatmap is kind-neutral.

## Verdict

Recorded 2026-11-07: variant **B (stat grid)**, one layout with per-kind slots.
Strength fills time / sets / volume; cardio fills moving / distance / pace; an
absent metric collapses rather than rendering zero. The ticket carries the full
resolution.
