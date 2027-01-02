import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrainingLog previousLog;
  final start = DateTime(2026, 11, 2);

  RunSummary runAt(String id, DateTime at, double km) => RunSummary(
    id: id,
    start: at,
    sport: RunSport.run,
    type: RunType.base,
    name: id,
    distanceM: km * 1000,
    movingSec: 1800,
  );

  void useRuns(List<RunSummary> runs) {
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      store: RunStore.instance,
      runs: runs,
    );
  }

  Programme testProgramme() => Programme(
    id: 'p-injury',
    name: 'Build',
    startDate: start,
    weeks: [for (var i = 0; i < 5; i++) ProgrammeWeek(phase: 'Base', targetKm: 20)],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    previousLog = TrainingLog.instance;
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.setAdaptive(true);
    useRuns(const []);
  });

  tearDown(() {
    TrainingLog.instance = previousLog;
    fit.toggleDiscipline('run');
  });

  test('flagging an injury cuts the weekly run target, clearing restores it', () {
    fit.setWeeklyRunTarget(30, now: start);
    final today = DateTime.now();
    fit.flagInjury(now: today);
    expect(fit.injuryFrom, DateTime(today.year, today.month, today.day));
    expect(fit.injuryActive, isTrue);
    expect(fit.weeklyRunTargetKm, 15);

    fit.clearInjury();
    expect(fit.injuryFrom, isNull);
    expect(fit.injuryActive, isFalse);
    expect(fit.weeklyRunTargetKm, 30);
  });

  test('the injury flag persists and is cleared by reset', () {
    fit.setWeeklyRunTarget(30, now: start);
    fit.flagInjury(now: start);
    fit.persistNow();

    fit.injuryFrom = null;
    fit.loadFromStore();
    expect(fit.injuryFrom, start);
    expect(fit.injuryScaleOn(start), 0.5);
    expect(fit.injuryScaleOn(start.add(const Duration(days: 7))), 0.7);
    expect(fit.injuryScaleOn(start.add(const Duration(days: 14))), 0.85);
    expect(fit.injuryScaleOn(start.add(const Duration(days: 21))), 1);

    fit.resetAllData();
    expect(fit.injuryFrom, isNull);
  });

  test('programme week targets follow the back-off ramp and restore', () {
    fit.saveProgramme(testProgramme());
    fit.setActiveProgramme('p-injury');
    final programme = fit.programmeById('p-injury')!;

    expect(fit.programmeWeekTargetKm(programme, 0, now: start), 20);

    fit.flagInjury(now: start);
    expect(fit.programmeWeekTargetKm(programme, 0, now: start), 10);
    expect(fit.programmeWeekTargetKm(programme, 1, now: start), 14);
    expect(fit.programmeWeekTargetKm(programme, 2, now: start), 17);
    expect(fit.programmeWeekTargetKm(programme, 3, now: start), 20);
    expect(fit.programmeWeekTargetKm(programme, 4, now: start), 20);
  });

  test('a week met at the cut target does not shrink the adaptive scale', () {
    fit.saveProgramme(testProgramme());
    fit.setActiveProgramme('p-injury');
    fit.flagInjury(now: start);

    // Week 0 target is cut to 10 km; running exactly that meets the week.
    useRuns([runAt('w0', start.add(const Duration(days: 1)), 10)]);
    fit.syncRunningBlock(now: start.add(const Duration(days: 7)));
    expect(fit.programmeAdaptive['p-injury']!['history']['0']['target'], 10);
    expect(fit.programmeAdaptive['p-injury']!['history']['0']['met'], isTrue);
    expect(fit.programmeAdaptive['p-injury']!['scale'], closeTo(1, 0.001));
  });

  test('the training load getter reads the logged activities', () {
    final now = DateTime.now();
    for (var i = 0; i < 10; i++) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
      fit.sessions.add(LoggedSession(day.add(const Duration(hours: 19)), 3600, const []));
    }
    final load = fit.trainingLoad;
    expect(load.present, isTrue);
    expect(load.latest, isNotNull);
    expect(load.weeklyLoad, greaterThan(0));
  });

  test('the training load getter is absent with no activities', () {
    expect(fit.trainingLoad.present, isFalse);
    expect(fit.trainingLoad.latest, isNull);
  });

  testWidgets('Progress shows training load and the injury flag toggles the back-off', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    fit.goProgress();
    await tester.pumpAndSettle();
    expect(find.text(t.trainingLoadTitle.toUpperCase()), findsNothing);

    final now = DateTime.now();
    fit.sessions.add(LoggedSession(now.add(const Duration(hours: 1)), 3600, const []));
    fit.notifyListeners();
    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    fit.goProgress();
    await tester.pumpAndSettle();
    expect(find.text(t.trainingLoadTitle.toUpperCase()), findsOneWidget);
    expect(find.text(t.trainingLoadFitness.toUpperCase()), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(TextButton, t.injuryFlag));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, t.injuryFlag));
    await tester.pumpAndSettle();
    expect(fit.injuryActive, isTrue);
    expect(find.text(t.injuryActive(50)), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(TextButton, t.injuryClear));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, t.injuryClear));
    await tester.pumpAndSettle();
    expect(fit.injuryActive, isFalse);
    expect(find.text(t.injuryActive(50)), findsNothing);
  });
}
