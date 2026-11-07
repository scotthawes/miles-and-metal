---
id: 05-summary-component-api
title: "Summary component API and kind adapters"
type: prototype
state: open
assignee:
blocked_by: [01, 04]
---
## Question

Prototype the shared summary component: one layout that renders a day, a week or
a month, fed by per-kind adapters. Build a rough, real-data-backed specimen of
the day summary with one strength entry and one cardio entry, and of the month
card, so the shape can be judged on screen rather than in prose.

The question it answers: does one component with adapters actually fit both
kinds, or do strength and cardio need different density and ordering? Link the
prototype as the ticket's asset and record the verdict in the resolution.

## Asset

- `docs/prototypes/summary/` — `index.html` (three variants), `prototype.js`,
  `rasterise.sh`, `notes.md`, `shots/`.
- Switch with `?variant=A|B|C` and filter with `?kind=all|strength|cardio`.
- Shots: `a-all.png` (shared row), `b-all.png` (stat grid), `c-all.png`
  (ledger), `b-strength.png`, `b-cardio.png` — 390×844 at 2×.
- Fixtures are realistic but invented: one strength activity, one run, a mixed
  November. The prototype is hosted in History and is throwaway.

## Verdict

Pending owner review.
