# Running in Soleus — plan index

Fork of `InlitX/GymMane` at `7579501`, branch `feat/running`.
Spec: [`spec.md`](spec.md) · Research: [`training-research.md`](training-research.md)
(session catalogue, Scullion/Luis Orta deep dives, wider plans and GymMane
programme implications) · Programme specs: [`programmes.md`](programmes.md),
[`programme-tailoring.md`](programme-tailoring.md), the UI polish pass
[`programme-ui-polish.md`](programme-ui-polish.md) and the simplification /
start-finish pass [`programme-ui-simplify.md`](programme-ui-simplify.md).

Tickets: the live queue is GitHub — [Running in Soleus #1](https://github.com/scotthawes/miles-and-metal/issues/1);
`issues/` keeps an archived copy of the original files.

## Ticket graph

```
01 model + store ──┬── 02 GPS recorder ──┬── 05 live screen + cues ── 06 intervals
                   │                     │
                   ├── 03 BLE strap ─────┘
                   │        │
                   ├── 04 zones          └── 11 permissions/onboarding
                   │    │
                   │    └── 07 run detail ── 08 history/progress
                   │
                   ├── 09 export + HC
                   │
10 sleep card ─────┘ (independent)
```

## Where it stands

- **Done in code:** model/store/migration, GPS recorder with sparse-fix distance,
  adaptive sampling, foreground service + notice/lap action, BLE HR strap,
  zones/HR settings, live screen + cues, intervals, run detail (HR chart, zone
  bars, elevation, route, splits/laps, rename, delete/undo, migrated-source
  note), GPX + FIT + sticker sharing, run list and History/Timeline/Progress
  integration through `TrainingLog`, Health Connect write-back/backfill/delete,
  sleep card, and the hybrid lifecycle (versioned backup/restore, symmetric
  clear/reset, auto-backup trigger over both kinds).
- **Restore correctness:** a restored run excludes the dead gap from elapsed,
  moving and split time, preserves pre-restore HR and pause timing, and a
  one-time `runTimingsV2` repair fixes run records saved under the old bloat,
  including sparse-route runs where the dead restore gap sits inside one split.
  Verified on device 2026-12-27: November totals went from 43h54 to 4h22 and the
  four bloated runs repaired to 35:56–44:11.
- **Adaptive progression:** strength targets ride with the routine/session and
  the session header shows the routine target; four-week running distance
  blocks are persisted, evaluated on completed weeks, and shown on Home and
  Progress.
- **Running-centric programmes (#21):** session purposes/notes/targets,
  multi-week programme model and completion state, pack import/export with an
  original licence-clean starter fixture, programme schedule screen with
  active switching and week phases, and Today integration for planned runs and
  routines (prefilled start, linked completion, manual done/undo). Spec:
  [`programmes.md`](programmes.md).
- **Adaptive progression verified on hardware (#19):** one lift through an
  adaptive phase and one running week with the latest build; all test data was
  restored afterwards.
## Order of work

1. 01 → 02 → 05 → 06 (the recorder spine, one vertical slice at a time)
2. 04 alongside 02; 03 once 01 and 02 are stable
3. 07 → 08 (make it reviewable)
4. 09 and 11 before calling it done
5. 10 whenever there is a spare hour

## Definition of done for the feature

- A run recorded on a real phone, screen locked, GPS + strap, intervals, cues,
  saved, reviewed, exported, and visible in Health Connect.
- `flutter analyze` clean and `flutter test` green (681 existing tests plus new ones).
- Works in airplane mode from start to finish.
- Backup/restore carries runs, templates and settings.

<!-- ci probe: temporary -->
