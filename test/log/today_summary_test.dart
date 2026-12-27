import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/ui/today_summary.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart' show titleCase;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    fit.resetAllData();
    fit.toggleDiscipline('run');
    setAppLanguage('en');
  });

  LoggedSession gym() => LoggedSession(
        DateTime.now(),
        1800,
        [
          LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60), LoggedSet(8, 60)]),
        ],
        name: 'Push A',
      );

  RunSummary run() => RunSummary(
        id: 'run-1',
        start: DateTime.now(),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Riverside',
        distanceM: 5000,
        movingSec: 1800,
      );

  Future<void> pump(WidgetTester tester, List<ActivityEntry> entries) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: TodaySummaryCard(entries: entries)),
        ),
      );

  testWidgets('a strength-only day makes the run the primary action', (tester) async {
    await pump(tester, [StrengthEntry(gym())]);

    expect(find.text('Push A'), findsOneWidget);
    expect(find.text(t.runStartTitle), findsOneWidget);
    expect(find.text(t.trainAgain), findsOneWidget);
    expect(find.text(t.volume), findsOneWidget);
    expect(find.text(fit.volumeLabel(960)), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
  });

  testWidgets('a cardio-only day makes the lift the primary action', (tester) async {
    await pump(tester, [CardioEntry(run())]);

    expect(find.text('Riverside'), findsOneWidget);
    expect(find.text(titleCase(t.startWorkout)), findsOneWidget);
    expect(find.text(t.runStartTitle), findsOneWidget);
    expect(find.text(t.runDistance), findsOneWidget);
    expect(find.text(fit.distanceLabel(5)), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
  });

  testWidgets('a mixed day offers both starts without a primary', (tester) async {
    await pump(tester, [StrengthEntry(gym()), CardioEntry(run())]);

    expect(find.text('Push A'), findsOneWidget);
    expect(find.text('Riverside'), findsOneWidget);
    expect(find.text(titleCase(t.startWorkout)), findsOneWidget);
    expect(find.text(t.runStartTitle), findsOneWidget);
  });
}
