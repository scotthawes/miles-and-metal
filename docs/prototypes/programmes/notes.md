# Programmes simplification prototype

Throwaway HTML prototype for #33. It checks whether the programme flow feels
calmer when the default path shows one plan, one week and one next action.

## Run it

Open `index.html` in a browser. Use the jump buttons above the phone to inspect
any screen, or click through the flow:

`My plan → Change plan → Setup → Preview → Start plan`

`My plan → Edit plan → session row`

## What this proposes

- **My plan** — one active-plan card: name, week/phase, weekly target/progress
  and today's session. `Edit plan` and `Change plan` are the only actions; New
  blank and Import live under the `···` menu.
- **Change plan** — one Gym / Running / Both choice, then three recommended
  family cards (name, one-line description, days/week). The rest are behind
  `Show all`. Long descriptions and source notes are gone from the list.
- **Setup** — only Goal, Experience and Days per week up front. Distance appears
  only for running/both. Everything else is behind a collapsed **More options**
  row: volume, recent race + pace, preferred days, session length, equipment
  and dates. The history note is one subtle line.
- **Preview** — compact plan summary with phases, first week expanded, and
  remaining weeks behind `Show all 8 weeks`. Sticky `Edit setup` / `Start plan`.
- **Editor** — Plan settings (name, notes, start date, share, delete) collapsed.
  One selected week with prev/next; only days with sessions are shown; a single
  `Add session` button replaces seven per-day plus buttons.
- **Session sheet** — shows just the chosen session, its targets, contextual
  move/remove actions, and a `Change session` picker. It no longer dumps every
  run session and routine into the sheet.

## What to judge

1. Is My plan too bare, or is it the right daily default?
2. Should Browse show three recommendations or all families straight away?
3. Is anything essential hidden too far inside More options?
4. Does Preview show enough before Start plan?
5. Does the Editor still feel capable without Plan settings and empty days
   taking up the first screen?

## Limits

- Plain HTML/CSS/JS, dark theme only, phone width 390.
- Fixture data only; no generator, store, adaptive state or persistence.
- Buttons that do not belong to the simplification (share, delete, target
  editor, closest session options) show a small toast instead of a full flow.
