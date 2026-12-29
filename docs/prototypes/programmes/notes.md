# Programmes simplification prototype

Throwaway HTML prototype for #33. It checks whether the programme flow feels
calmer when the default path shows one plan, one week and one next action.

## Run it

Open `index.html` in a browser. Use the jump buttons above the phone to inspect
any screen, or click through the lifecycle:

`No plan → Choose a plan → Setup → Preview → Start plan → My plan → Complete`

`My plan → Schedule → session row`

## What this proposes

- **Lifecycle: start once, follow, finish.** The default path is not built
  around changing plans. While a plan is active it is the only plan on screen;
  switching lives under the `···` menu with a clear replacement hint, not as a
  primary button.
- **No plan** — a single empty-state card: “Start a plan” with one
  `Choose a plan` action.
- **My plan** — one active-plan card: name, week/phase, weekly target/progress,
  today's session and a quiet `View 8-week schedule` row. Overflow has Switch
  plan, New blank, Import and Finish plan.
- **Complete** — clear end state with the finished plan summary and `Start next
  plan` / `Done`.
- **Choose a plan** — one Gym / Running / Both choice, then three recommended
  family cards (name, one-line description, days/week). The rest are behind
  `Show all`. Long descriptions and source notes are gone from the list. From
  an active plan this becomes **Switch plan** and carries a replacement hint.
- **Setup** — only Goal, Experience and Days per week up front. Distance appears
  only for running/both. Everything else is behind a collapsed **More options**
  row: volume, recent race + pace, preferred days, session length, equipment
  and dates. The history note is one subtle line.
- **Preview** — compact plan summary with phases, first week expanded, and
  remaining weeks behind `Show all 8 weeks`. Sticky `Edit setup` / `Start plan`.
- **Schedule** — Plan settings (name, notes, start date, share, delete)
  collapsed. One selected week with prev/next; only days with sessions are
  shown; a single `Add session` button replaces seven per-day plus buttons.
- **Session sheet** — shows just the chosen session, its targets, contextual
  move/remove actions, and a `Change session` picker. It no longer dumps every
  run session and routine into the sheet.

## What to judge

1. Does the start → follow → complete lifecycle read clearly?
2. Is Switch plan hidden far enough without making it hard to find when
   genuinely needed?
3. Should Browse show three recommendations or all families straight away?
4. Is anything essential hidden too far inside More options?
5. Does Schedule still feel capable without Plan settings and empty days taking
   up the first screen?

## Limits

- Plain HTML/CSS/JS, dark theme only, phone width 390.
- Fixture data only; no generator, store, adaptive state or persistence.
- Buttons that do not belong to the simplification (share, delete, target
  editor, closest session options) show a small toast instead of a full flow.
