# Plan — native RemoteViews home-screen widgets

**Status:** implemented (2026-12-26)
**Trigger:** phone home-screen layout and GymMane widget design felt wrong; the
five bound GymMane widgets were fixed-size pre-rendered bitmaps (Today 120×120,
Week 320×150, etc.) rendered by Flutter and applied as `ImageView` bitmaps, so
text scaled poorly on a 4×3 One UI grid and looked off-design.

## Decision (user-selected)

- **Style:** minimal **native Android RemoteViews cards** — no bitmap widgets on
  Android; crisp text, rounded card, big metric + thin progress bar, light/dark
  adaptive (`values` / `values-night` colour resources).
- **Widgets:** **all 8** restyled: Today, Week, Heatmap, Stats, Body, Calories,
  Water, Protein.
- iOS keeps existing Flutter-rendered widget views (rendering branch retained).
- Nutrition widgets keep tap-to-log (pending `nutri_pending` / broadcast add);
  tapping a nutrition widget opens the nutrition screen via `gymmane_open`.
- Widget receiver labels are distinct (`Today`, `Week`, …) and picker previews
  use `previewLayout` on the native layouts instead of the old bitmap PNGs.
- Rollover: Today/Week/Calories recompute freshness from `today_stamp`,
  `week_start`/`week_first` and `nutri_day` so midnight alarms do not show
  yesterday's state.
- Layouts use only RemoteViews-supported tags (`TextView`, `ImageView`,
  `ProgressBar`, `LinearLayout`, `FrameLayout`).

## Seams

1. `HomeWidgetBridge.update()` — saves widget display data via `HomeWidget
   .saveWidgetData` for Android (`androidNativeStrings` / `_saveAndroidNative`),
   still renders Flutter images only on iOS; tests still cover the Flutter views
   for iOS.
2. Android `AppWidgetProvider` classes in `NativeWidgets.kt` — inflate native
   layouts and bind text/progress/icons from `widgetData`; the shared
   `DayWidgetProvider` keeps midnight/time-change rollover scheduling.
3. `flutter build apk --release --split-per-abi --target-platform android-arm64`
   + `adb install -r`; verified with `flutter test`, `flutter analyze`,
   `flutter build`, and phone UI hierarchy dumps (`uiautomator dump`).

## Verification

- `flutter test test/home_widgets_test.dart` — 5 tests pass (including native
  Android string/localization checks).
- `flutter analyze lib/services/home_widget_bridge.dart test/home_widgets_test.dart`
  — no issues.
- Full `flutter test`: 1308 passed, 1 unrelated pre-existing failure in
  `health_test.dart` (#281 sleep-total date check).
- Built arm64 release APK with Android SDK
  `/opt/homebrew/share/android-commandlinetools`; installed on SM-A127F
  (`R58RA4F5X6N`).
- Verified all 8 native cards on the launcher: Calories (page 1), Today, Water
  and Week (page 4), Stats and Protein (page 5), Heatmap and Body (page 6);
  distinct picker labels and native previews shown.
- Water `+ 250 ml` tap updated the card (`0` → `0.3 L`), the app consumed the
  pending entry into Today's log (Nutrition shows `0.25 / 2.75 L`), and the
  `gymmane_open=nutrition` route opens the Nutrition screen.
