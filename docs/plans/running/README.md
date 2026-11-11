# Running in GymMane — plan index

Fork of `InlitX/GymMane` at `7579501`, branch `feat/running`.
Spec: [`spec.md`](spec.md).

Tickets: the live queue is GitHub — [Running in GymMane #1](https://github.com/scotthawes/GymMane/issues/1);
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

- **Done:** 01 model/store/migration, 02 GPS recorder, 03 heart-rate strap,
  04 zones and HR settings, 05 live run screen and cues.
- **Left in 05:** notification lap action, whole-screen widget test (needs a
  controller seam on `RunScreen`); in 02, the adaptive GPS interval (fixed 1 Hz
  today).
- **07 partly built:** a runs list (Settings → Runs) and a run detail screen —
  stats, route polyline, splits, laps, rename, delete with undo. Still open in
  07: HR chart, zone bars, elevation gain, share sticker.
- **The app now has one training log.** `TrainingLog` (`lib/log/`, ADR 0001)
  answers day and month questions over gym sessions and run summaries, and runs
  count as workouts and moving time, never as sets or tonnage. History is one
  interleaved month list; a run-only day is a training day.
- **Next:** 06 intervals, finish 07 (HR chart, zone bars, elevation, sticker),
  then the rest of 08 (heatmap, streak, Progress totals, Timeline, share and
  Health Connect still read `fit.sessions`); 09 and 11 before calling it done;
  10 whenever.
- A run recorded today already carries distance, splits, laps and heart rate
  (strap, else Health Connect).
- **The Android half compiles and packages, and has still never run.**
  `HrBridge.kt`, `LocationBridge.kt` and `RunService.kt` pass
  `:app:compileDebugKotlin`, and `:app:assembleDebug` produces an installable
  APK. What remains unproven is behaviour: permissions, locked-screen
  recording, strap drop/recovery and a saved run all need a phone.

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
