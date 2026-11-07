---
id: 06-home-today-layout
title: "Home and Today for a hybrid athlete"
type: prototype
state: closed
assignee:
blocked_by: [05]
---
## Question

Prototype Home's Today and week stats with strength and cardio as peers: what
leads, how the week's balance reads, what a rest day looks like, and where a
"start" action sits for each kind. Use the shared summary component from the
previous ticket.

The question: what does a hybrid athlete need at a glance first thing, and does
the current strength-first arrangement survive it? Record the verdict, not just
the pictures.

## Asset

- `docs/prototypes/home/` — `index.html`, `prototype.js`, `rasterise.sh`,
  `notes.md`, `shots/`.
- Switch with `?variant=A|B|C` and the day state with `?day=strength|run|mixed|rest`.
- Shots: `a-strength`, `a-run`, `a-mixed`, `a-rest`, `b-mixed`, `b-strength`,
  `c-mixed` — 390×844 at 2×.
- Variants: A Today-first hero, B two peer cards, C day agenda. The week card is
  shared so the Today question is isolated.

## Verdict

Settled 2026-11-07 after reviewing the seven shots.

- **Variant A — Today-first hero.** Today leads with what was done or planned,
  whichever kind. The single hero survives; the strength-first default does not.
- **After one kind is done, the remaining kind becomes the primary action**;
  logging another of the completed kind is secondary. Before anything is done,
  both starts are available.
- **Rest is permission**: two equal optional actions (light lift / easy run), no
  primary, and copy that says skipping is fine.
- **Week card**: four separate tiles (activities, time, distance, volume), one
  stacked bar of time by kind, and a 7-day goal ring. Distance and volume never
  share a series.
- The shared B card carries the completed activity inside the hero; the week
  card is shared by Home and the day sheet.

Recorded in `docs/plans/hybrid-athlete/spec.md` (Summary layer, Testing) and the
map.
