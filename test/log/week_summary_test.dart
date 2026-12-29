import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/log/ui/week_summary.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, 12);
  }

  LoggedSession gym() => LoggedSession(
        today(),
        1800,
        [
          LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60), LoggedSet(8, 60)]),
        ],
      );

  RunSummary run() => RunSummary(
        id: 'run-1',
        start: today(),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Morning',
        distanceM: 5000,
        movingSec: 1800,
      );

  Future<void> pump(WidgetTester tester, {List<RunSummary> runs = const []}) async {
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      runs: runs,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: WeekSummaryCard()),
      ),
    );
  }

  testWidgets('a mixed week shows distance and volume in separate tiles', (tester) async {
    fit.sessions.add(gym());
    await pump(tester, runs: [run()]);

    expect(find.text(t.statWorkouts), findsOneWidget);
    expect(find.text(t.timeCaps), findsOneWidget);
    expect(find.text(t.runDistance), findsOneWidget);
    expect(find.text(t.volume), findsOneWidget);
    expect(find.text(fit.distanceLabel(5)), findsOneWidget);
    expect(find.text(fit.volumeLabel(960)), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a cardio-only week shows a dash for volume', (tester) async {
    await pump(tester, runs: [run()]);

    expect(find.text(fit.distanceLabel(5)), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });
}
