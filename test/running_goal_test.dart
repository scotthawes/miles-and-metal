import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  RunSummary runAt(String id, DateTime start, double km, {RunSport sport = RunSport.run}) => RunSummary(
        id: id,
        start: start,
        sport: sport,
        type: RunType.free,
        name: id,
        distanceM: km * 1000,
        movingSec: 1800,
      );

  void useRuns(List<RunSummary> runs) {
    TrainingLog.instance = TrainingLog(sessions: () => fit.sessions, isCardio: fit.isCardio, runs: runs);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.setAdaptive(true);
    fit.persistNow();
    useRuns(const []);
    setAppLanguage('en');
  });

  tearDown(() {
    fit.toggleDiscipline('run');
    setAppLanguage('en');
  });

  test('the weekly run target persists and is not asked again', () {
    fit.setWeeklyRunTarget(30, now: DateTime(2026, 11, 4));
    fit.persistNow();
    expect(fit.weeklyRunTargetKm, 30);

    fit.runBlockStartKm = null;
    fit.loadFromStore();
    expect(fit.weeklyRunTargetKm, 30);
    expect(fit.runBlockWeek, 1);
    expect(fit.runBlockWeekKey, isNotNull);
  });

  test('the first-target prompt is recorded once and cleared by reset', () {
    fit.markRunGoalAsked();
    fit.persistNow();
    fit.runGoalAsked = false;
    fit.loadFromStore();
    expect(fit.runGoalAsked, isTrue);

    fit.setWeeklyRunTarget(12, now: DateTime(2026, 11, 4));
    expect(fit.runGoalAsked, isTrue);

    fit.resetAllData();
    expect(fit.runGoalAsked, isFalse);
  });

  test('a met week advances, a short week holds, and week four starts a new block', () {
    fit.setWeeklyRunTarget(30, now: DateTime(2026, 11, 4));
    useRuns([
      runAt('a', DateTime(2026, 11, 3, 7), 15),
      runAt('b', DateTime(2026, 11, 5, 7), 15, sport: RunSport.ride),
    ]);
    fit.syncRunningBlock(now: DateTime(2026, 11, 11));
    expect(fit.runBlockWeek, 2);
    expect(fit.weeklyRunTargetKm, 33);

    useRuns(const []);
    fit.syncRunningBlock(now: DateTime(2026, 11, 18));
    expect(fit.runBlockWeek, 2, reason: 'a short week holds');
    expect(fit.weeklyRunTargetKm, 33);

    useRuns([runAt('c', DateTime(2026, 11, 17, 7), 33)]);
    fit.syncRunningBlock(now: DateTime(2026, 11, 25));
    expect(fit.runBlockWeek, 3);
    expect(fit.weeklyRunTargetKm, 36);

    useRuns([runAt('d', DateTime(2026, 11, 24, 7), 36)]);
    fit.syncRunningBlock(now: DateTime(2026, 12, 2));
    expect(fit.runBlockWeek, 4);
    expect(fit.weeklyRunTargetKm, 21);

    useRuns([runAt('e', DateTime(2026, 12, 1, 7), 21)]);
    fit.syncRunningBlock(now: DateTime(2026, 12, 9));
    expect(fit.runBlockWeek, 1);
    expect(fit.weeklyRunTargetKm, 36);
  });

  testWidgets('Home and Progress show the running goal only when it exists', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    expect(find.text(t.runGoalTitle.toUpperCase()), findsNothing);

    fit.setWeeklyRunTarget(30, now: DateTime.now());
    fit.persistNow();
    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    expect(find.text(t.runGoalTitle.toUpperCase()), findsOneWidget);
    expect(find.text(t.runGoalWeek('1')), findsWidgets);
    expect(find.text(t.runGoalNext('33.0')), findsWidgets);

    fit.goProgress();
    await tester.pumpAndSettle();
    expect(find.text(t.runGoalTitle.toUpperCase()), findsOneWidget);
  });
}
