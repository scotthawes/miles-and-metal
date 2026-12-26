# Plan — minimal home-screen widgets + colour schemes

**Status:** implemented and verified on device (2026-12-26)
**Trigger:** prototype iterations (v1–v10) converged on a minimal home screen:
three small GymMane widgets, eight folders, and four widget colour schemes.

## Final slate

- **Run today** (4×1): today's run distance + time/pace + 7 split bars; rest
  state shows `Rest` + `Start run →`.
- **This week** (2×1): weekly running km + run count + 7 day distance bars.
- **Next workout** (2×1): next planned routine name + weekday (or `Today`).
  No duration, plan dots, exercises or muscle list.
- **Body** (4×2, optional): real front/back muscle map + trained count only.
  Replaces the old text-body 4×3 layout.
- Existing legacy widgets remain in the picker, unchanged (System resources).

## Colour schemes

- One app preference `widgetScheme`: `system` (default), `light`, `dark`,
  `transparent`.
- `System` follows OS night mode; explicit light/dark pins the card; transparent
  resolves to a translucent glass card using OS contrast (no blur dependency in
  RemoteViews).
- Native widgets set root card drawable, text colours and generated chart/map
  bitmaps from the resolved palette.

## Seams

1. `SettingsState.widgetScheme` persisted in FitState (`_loadToggles`,
   `toJson`), setter refreshes widgets; settings `widgets` section has a
   **Widget theme** row (System / Light / Dark / Transparent). OS brightness
   changes refresh widgets for `system` and `transparent` even when the app
   theme is pinned (`SettingsState.systemBrightnessChanged`).
2. `HomeWidgetBridge`: save `widget_scheme`, run-today keys (incl. split paces
   from `RunStore.load`), week-run daily km, and next-workout routine/day.
3. Android `NativeWidgets.kt` + `MinimalWidgets.kt` / `WidgetStyle.kt` /
   `WidgetCharts.kt` / `BodyArt.kt`:
   - three new providers/layouts (`widget_run_today`, `widget_week_run`,
     `widget_next_workout`), manifest receivers + appwidget info (4×1 / 2×1),
     30-minute update fallback so System mode converges after process death;
   - Body layout rewritten 4×2 with `assets/body_paths.json` from
     `lib/catalog/body_svg.dart` rendered with Canvas (`PathParser`, added
     `androidx.core:core:1.13.1`);
   - split/week bars rendered as small native bitmaps.
   - `WidgetStyle.isNight` reads `UiModeManager.getNightMode()` (with system
     config fallback) so palette resolution is not stale during a configuration
     broadcast.
4. `MainActivity`: routes `gymmane_open` (`run`, `runs`, `routines`, `progress`)
   to the matching screens; dynamic `ACTION_CONFIGURATION_CHANGED` receiver
   debounces `MinimalWidgets.refreshAll` (250 ms) so System/Transparent widgets
   repaint on OS dark-mode toggles while the process is alive.
5. iOS Flutter widget rendering path stays; new widget data builder is pure and
   tested.

## Verification (build15, 2026-12-26)

- `flutter analyze --no-pub` — no issues.
- `flutter test test/home_widgets_test.dart test/settings_test.dart` — pass;
  full suite run recorded separately (known pre-existing failure:
  `test/health_test.dart` #281 sleep total, unrelated).
- Release APK built (`flutter build apk --release --split-per-abi
  --target-platform android-arm64`) and installed on SM-A127F (`R58RA4F5X6N`).
- Added all four widgets through Settings → Widgets using the Samsung launcher
  pin flow; all render with no "Can't load widget" fallback.
- UI hierarchy confirmed:
  - Run today: `RUN TODAY` / `Rest` / `Start a run →`; tapping rest state opens
    the Run screen (test recording discarded).
  - This week: `THIS WEEK` / `0 Runs` / `0.0 km` + 7 track bars; tapping opens
    Runs history.
  - Next workout: `NEXT WORKOUT` / `None` (phone has no routines); tapping
    opens Routines.
  - Body: `MUSCLE MAP` / `0/14` + rendered front/back body map; tapping opens
    Progress.
- Schemes: switching Widget theme System / Light / Dark / Transparent changes
  the widget card + body map pixels (Light `#FFF3DB`, Dark `#3C3018`, glass
  shows wallpaper through; screenshot colours carry the phone's Eye comfort
  shield tint). With System selected, toggling OS dark→light→dark from the home
  screen updates Body (and the other curated widgets) within 2 s.
