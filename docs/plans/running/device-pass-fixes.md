# Device-pass fixes — start sheet, save summary, null-island route

Tickets: 05 (live run screen) and 02 (GPS recorder). Found on the first run
this branch ever executed on hardware (SM-A127F, Android 13, build `7f1ebcc`).

## What the device run showed

Three runs saved at 17:18, 17:21 and 17:22 on 2026-11-06:

| Run | source | distance | route | laps |
|---|---|---|---|---|
| `run-1793985529564` | gps | 0.0 | 132 points, all `[0,0]` | 0 |
| `run-1793985710847` | gps | 0.0 | 46 points, all `[0,0]` | 0 |
| `run-1793985771799` | gps | 0.0 | 42 points, all `[0,0]` | 2 |

Observations from the phone, all reproducible:

1. After pressing Start in the run setup sheet, the **workout Start sheet
   stayed on screen**, over the live run. The setup sheet is a second modal on
   top of it and `_start()` pops exactly one route.
2. **No summary or save step**: holding stop saved immediately, showed a
   snackbar that could not be seen because the route popped, and landed on
   Exercises. The spec's UX says "After. Summary → save."
3. **Null-island route points**: with no usable fix the phone's provider
   delivered `lat/lon 0.0` with `accuracy 0` at 1 Hz, and the recorder trusted
   every one because `trusts()` only checked an upper accuracy bound.

## Changes

`lib/runs/ui/run_start_sheet.dart` — `_start()` and `_resume()` close the
whole sheet stack (`popUntil(isFirst)`) before pushing the run route, so the
live screen is what the user sees.

`lib/runs/ui/run_summary_sheet.dart` (new) — the after-run summary the spec
asks for: distance, moving time, splits, and an editable name with Save and
Discard. Save keeps the name; Discard deletes the run.

`lib/runs/run_controller.dart` — split `finish()` into `stop()` (produce the
session, save nothing) and `save()` (persist, clear the checkpoint). `finish()`
keeps its old contract for existing callers and tests.

`lib/runs/recorder/distance.dart` — `trusts()` rejects a fix whose accuracy is
unknown or zero, and rejects `0,0` coordinates. A provider with no fix now
records no track rather than a track at null island.

## Tests

- `run_distance_test`: `(0,0)` and zero-accuracy fixes are not trusted, and a
  run fed only those records no points.
- `run_controller_test`: `stop()` does not write; `save()` does.
- `run_screen_test`: the summary returns the edited name on save and null on
  discard.
- `run_start_sheet_test`: starting from the nested sheet leaves no sheet on
  screen and pushes the run route.

## Out of scope

Ticket 07 (run detail, route chart, export), the notification lap action, and
the treadmill question — that will be re-tested on the phone once the sheet
stack is fixed, since the leftover sheet is the most likely cause of the
switch appearing not to apply.
