# Running in GymMane — plan index

Fork of `InlitX/GymMane` at `7579501`, branch `feat/running`.
Spec: [`spec.md`](spec.md).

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

- **Done:** 01 model/store/migration, 02 GPS recorder, 03 heart-rate strap,
  04 zones and HR settings.
- **Next:** 05 live run screen and cues (02 and 04 are both in), then 06;
  07 → 08 after 05; 09 and 11 before calling it done; 10 whenever.
- A run recorded today already carries distance, splits, laps and heart rate
  (strap, else Health Connect) — there is simply no screen to start one yet.
  05 is what makes the feature usable.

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
