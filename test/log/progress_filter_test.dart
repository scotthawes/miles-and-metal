import 'package:flutter_test/flutter_test.dart';import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/log/ui/progress/progress_page.dart' show ProgressView, progressKind;
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/progress_reminder.dart';
import 'package:gymmane/services/train_reminder.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bench = kExercises.firstWhere((e) => e.name == 'Barbell Bench Press');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    ProgressReminder.instance.enabled = false;
    TrainReminder.instance.enabled = false;
    fit.resetAllData();
    fit.completeOnboarding();
    setAppLanguage('en');
    fit.sessions.add(LoggedSession(
      DateTime.now().subtract(const Duration(days: 2)),
      3600,
      [
        LoggedExercise(bench.id, bench.name, bench.primary, [LoggedSet(8, 70)]),
      ],
    ));
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      runs: [
        RunSummary(
          id: 'run-filter',
          start: DateTime.now().subtract(const Duration(days: 1)),
          sport: RunSport.run,
          type: RunType.free,
          name: 'Morning',
          distanceM: 5000,
          movingSec: 1800,
        ),
      ],
    );
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the kind filter swaps the hero and hides the other kind', (tester) async {
    fit.route = 'progress';
    await tester.pumpWidget(const GymManeApp());
    await settle(tester);

    expect(find.text(t.timeCaps), findsWidgets);
    expect(find.text(t.muscleMap), findsOneWidget);
    expect(find.text(t.runsTitle), findsWidgets);

    progressKind.value = ProgressView.cardio;
    await settle(tester);

    expect(find.text(t.muscleMap), findsNothing);
    expect(find.text(t.runDistance), findsWidgets);

    progressKind.value = ProgressView.strength;
    await settle(tester);

    expect(find.text(t.muscleMap), findsOneWidget);
    expect(find.text(t.tileVolume30.toUpperCase()), findsWidgets);
    expect(find.text(t.runPace), findsNothing);
  });
}
