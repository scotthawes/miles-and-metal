import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/exercise.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/home_widget_bridge.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_colors.dart';
import 'package:gymmane/widgets/home_widget_views.dart';

void main() {
  Future<void> draw(WidgetTester tester, Widget view) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: view),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  for (final (name, gc) in [('dark', GymColors.dark), ('light', GymColors.light)]) {
    testWidgets('the four home widgets draw in $name without overflowing', (tester) async {
      await draw(tester, HeatmapWidgetView(gc: gc, levels: List.filled(182, 2), streak: 12));
      await draw(tester,
          StatsWidgetView(gc: gc, streak: 12, sessionsThisWeek: 3, goalPct: 75));
      await draw(
          tester,
          BodyWidgetView(
            gc: gc,
            days: 7,
            intensity: const {'chest': 1.0, 'back': 0.5, 'quads': 0.1},
          ));
      await draw(tester, TodayWidgetView(gc: gc, done: true, planned: true, streak: 12));
      await draw(tester, TodayWidgetView(gc: gc, done: false, planned: true, streak: 0));
      await draw(tester, TodayWidgetView(gc: gc, done: false, planned: false, streak: 0));
    });
  }

  testWidgets('the iOS sizes draw without a frame and without overflowing', (tester) async {
    const gc = GymColors.dark;
    await draw(tester,
        HeatmapWidgetView(gc: gc, levels: List.filled(182, 3), streak: 40, framed: false));
    await draw(tester,
        const StatsWidgetView(gc: gc, streak: 120, sessionsThisWeek: 5, goalPct: 100, framed: false));
    await draw(
        tester,
        const BodyWidgetView(
          gc: gc,
          days: 7,
          intensity: {'chest': 1.0, 'back': 0.5, 'quads': 0.1},
          size: Size(320, 336),
          framed: false,
        ));
    await draw(
        tester,
        const TodayWidgetView(
            gc: gc, done: false, planned: true, streak: 3, size: Size(155, 155), framed: false));
  });

  testWidgets('the muscle map widget survives an empty history', (tester) async {
    await draw(tester,
        const BodyWidgetView(gc: GymColors.dark, days: 7, intensity: {}));
  });

  test('native Android widget strings stay localized and coherent', () {
    setAppLanguage('es');
    addTearDown(() => setAppLanguage('en'));
    final levels = [...List.filled(180, 0), 2, 1];
    final data = HomeWidgetBridge.androidNativeStrings(
      now: DateTime(2026, 12, 26),
      plannedToday: false,
      week: const [true, true, false, false, false, false, false],
      levels: levels,
      heat: const {'chest': 0.8, 'back': 0.4, 'quads': 0.0},
    );
    expect(data['w_week_title'], t.thisWeek);
    expect(data['w_week_count'], '2');
    expect(data['w_week_progress'], '${(2 / fit.weeklyTarget * 100).round().clamp(0, 100)}');
    expect(data['w_week_done'], '1100000');
    expect(data['w_body_count'], '2/${kMuscles.length}');
    expect(data['w_body_progress'], '${(2 / kMuscles.length * 100).round()}');
    expect(data['w_body_unit'], isEmpty);
    expect(data['w_body_top'], contains(muscleLabel('chest')));
    expect(data['w_heat_caption'], '2 / 182');
    expect(data['w_heat_progress'], '${(2 / 182 * 100).round()}');
    expect(data['w_today_label'], t.today);
    expect(data['w_kcal_p_goal'], '${fit.goalsFor(DateTime(2026, 12, 26)).protein}');
    expect(data['widget_scheme'], fit.widgetScheme);
    expect(data['w_body_intensity'], contains('chest:0.800'));
  });

  test('native Android run widgets show today, week and next workout', () {
    setAppLanguage('en');
    addTearDown(() => setAppLanguage('en'));
    final now = DateTime(2026, 12, 26, 12);
    RunSummary run(String id, DateTime start, double m, int sec, RunSport sport) => RunSummary(
          id: id,
          start: start,
          sport: sport,
          type: RunType.base,
          name: '',
          distanceM: m,
          movingSec: sec,
        );
    final runs = [
      run('today', now.subtract(const Duration(hours: 1)), 6400, 1932, RunSport.run),
      run('tue', DateTime(2026, 12, 22, 7), 5000, 1620, RunSport.run),
      run('ride', DateTime(2026, 12, 24, 7), 20000, 3600, RunSport.ride),
    ];
    final data = HomeWidgetBridge.androidRunStrings(
      now: now,
      runs: runs,
      weekStart: DateTime(2026, 12, 21),
      todayIndex: 5,
      splits: const [302, 298, 301],
      nextName: 'Push A',
      nextWhen: 'Mon',
    );
    expect(data['w_run_state'], 'done');
    expect(data['w_run_title'], t.widgetRunToday);
    expect(data['w_run_distance'], '6.4');
    expect(data['w_run_unit'], t.runKm);
    expect(data['w_run_time'], '32:12');
    expect(data['w_run_pace'], '5:02 /${t.runKm}');
    expect(data['w_run_splits'], '302,298,301');
    expect(data['w_weekrun_km'], '11.4');
    expect(data['w_weekrun_runs'], '2');
    expect(data['w_weekrun_bars'], '0.00,5.00,0.00,0.00,0.00,6.40,0.00');
    expect(data['w_weekrun_today'], '5');
    expect(data['w_next_name'], 'Push A');
    expect(data['w_next_when'], 'Mon');

    final rest = HomeWidgetBridge.androidRunStrings(
      now: DateTime(2026, 12, 27, 10),
      runs: const [],
      weekStart: DateTime(2026, 12, 28),
      todayIndex: 6,
    );
    expect(rest['w_run_state'], 'rest');
    expect(rest['w_run_rest'], t.widgetRunRest);
    expect(rest['w_run_title'], t.widgetRunToday);
    expect(rest['w_run_action'], contains(t.runStartTitle));
    expect(rest['w_weekrun_km'], '0.0');
    expect(rest['w_next_name'], t.none);
    expect(rest['w_weekrun_bars'], '0.00,0.00,0.00,0.00,0.00,0.00,0.00');
  });
}
