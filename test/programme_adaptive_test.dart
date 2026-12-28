import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/programme_today_card.dart';
import 'package:gymmane/screens/programme_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrainingLog previousLog;
  late String bench;

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    previousLog = TrainingLog.instance;
    fit.onboarded = true;
    fit.setUnits('kg');
    fit.autoAdvance = false;
    setAppLanguage('en');
    bench = fit.matchExerciseByName('Bench Press')!.id;
  });

  tearDown(() {
    TrainingLog.instance = previousLog;
    if (fit.session != null) fit.saveAndExit();
  });

  Routine liftRoutine() {
    final id = fit.createRoutine('Lift A');
    fit.toggleRoutineExercise(id, bench);
    fit.setPlannedSets(id, bench, [
      for (var i = 0; i < 3; i++) const PlannedSet(reps: 8, weightKg: 60),
    ]);
    return fit.routineById(id)!;
  }

  ProgrammeSlot liftSlot(String routineId, {bool manual = false}) => ProgrammeSlot.routine(
        routineId,
        plannedOverrides: {
          bench: [
            for (var i = 0; i < 3; i++) const PlannedSet(reps: 8, weightKg: 60),
          ],
        },
        manualTargets: manual ? {bench} : const {},
      );

  void finishLift(Routine routine, ProgrammeSlotRef ref, int reps) {
    fit.startRoutine(routine, programmeSlot: ref);
    fit.endCountdown();
    final s = fit.session!;
    s.loggedAt = DateTime(2026, 1, 1 + ref.weekday + ref.weekIndex * 7, 12);
    final count = s.exercises.first.sets.where((set) => set.counts).length;
    for (var i = 0; i < count; i++) {
      fit.setSessionReps(0, i, reps);
      fit.toggleSet(0, i);
    }
    fit.finishSession();
    fit.saveAndExit();
  }

  List<PlannedSet> slotTargets(String programmeId, int week, int weekday, int slot) =>
      fit.programmeById(programmeId)!.weeks[week].slotsOn(weekday)[slot].plannedOverrides[bench]!;

  RunSummary runAt(String id, DateTime start, double km) => RunSummary(
        id: id,
        start: start,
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

  test('completing a planned lift updates future slot targets, routine default and respects manual slots', () async {
    fit.setAdaptive(true);
    final routine = liftRoutine();
    fit.saveProgramme(Programme(
      id: 'p-lift-adapt',
      name: 'Lift block',
      startDate: DateTime(2026, 12, 28),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [liftSlot(routine.id)],
        }),
        ProgrammeWeek(phase: 'Build', days: {
          1: [liftSlot(routine.id)],
          3: [liftSlot(routine.id, manual: true)],
        }),
        ProgrammeWeek(phase: 'Peak', days: {
          1: [liftSlot(routine.id)],
        }),
      ],
    ));
    fit.setActiveProgramme('p-lift-adapt');
    const ref = ProgrammeSlotRef(programmeId: 'p-lift-adapt', weekIndex: 0, weekday: 1, slotIndex: 0);

    finishLift(routine, ref, 8);

    expect(fit.routineById(routine.id)!.plan[bench]!.first.reps, 9);
    expect(slotTargets('p-lift-adapt', 1, 1, 0).first.reps, 9);
    expect(slotTargets('p-lift-adapt', 2, 1, 0).first.reps, 9);
    expect(slotTargets('p-lift-adapt', 1, 3, 0).first.reps, 8,
        reason: 'manual future target is not overwritten');
    expect(fit.programmeById('p-lift-adapt')!.weeks[1].slotsOn(3).single.manualTargets, {bench});
    expect(fit.latestProgrammeLiftAdaptationWeek('p-lift-adapt'), 1);

    fit.persistNow();
    fit.loadFromStore();
    expect(slotTargets('p-lift-adapt', 2, 1, 0).first.reps, 9);
    expect(slotTargets('p-lift-adapt', 1, 3, 0).first.reps, 8);
  });

  test('three missed programme lifts deload routine and future non-manual slots', () {
    fit.setAdaptive(true);
    final routine = liftRoutine();
    fit.saveProgramme(Programme(
      id: 'p-lift-deload',
      name: 'Deload block',
      startDate: DateTime(2026, 12, 28),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [liftSlot(routine.id)],
          2: [liftSlot(routine.id)],
          3: [liftSlot(routine.id)],
        }),
        ProgrammeWeek(phase: 'Build', days: {
          1: [liftSlot(routine.id)],
          2: [liftSlot(routine.id, manual: true)],
        }),
      ],
    ));
    fit.setActiveProgramme('p-lift-deload');

    for (var day = 1; day <= 3; day++) {
      finishLift(
        fit.routineById(routine.id)!,
        ProgrammeSlotRef(programmeId: 'p-lift-deload', weekIndex: 0, weekday: day, slotIndex: 0),
        7,
      );
    }

    expect(fit.routineById(routine.id)!.plan[bench]!.first.reps, 8);
    expect(fit.routineById(routine.id)!.plan[bench]!.first.weightKg, 55);
    expect(slotTargets('p-lift-deload', 1, 1, 0).first.weightKg, 55);
    expect(slotTargets('p-lift-deload', 1, 2, 0).first.weightKg, 60);
  });

  test('programme run volume scales back on missed weeks, recovers on met weeks and overrides recovery/taper', () async {
    fit.toggleDiscipline('run');
    fit.setAdaptive(true);
    useRuns(const []);
    final start = DateTime(2026, 11, 2);
    fit.saveProgramme(Programme(
      id: 'p-run-adapt',
      name: 'Run block',
      startDate: start,
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20),
        ProgrammeWeek(phase: 'Base', targetKm: 22),
        ProgrammeWeek(phase: 'Recovery', targetKm: 15),
        ProgrammeWeek(phase: 'Build', targetKm: 24),
        ProgrammeWeek(phase: 'Taper', targetKm: 12),
      ],
    ));
    fit.setActiveProgramme('p-run-adapt');
    fit.setWeeklyRunTarget(30, now: start);
    expect(fit.hasRunningGoal, isFalse, reason: 'legacy Running block is suppressed for a programme');
    expect(fit.weeklyRunTargetKm, isNull);

    // Week 0 missed: 10 km vs 20 km target -> scale 0.9.
    useRuns([runAt('w0', DateTime(2026, 11, 3), 10)]);
    fit.syncRunningBlock(now: DateTime(2026, 11, 9));
    var programme = fit.programmeById('p-run-adapt')!;
    expect(fit.programmeWeekTargetKm(programme, 1), closeTo(19.8, 0.01));
    expect(fit.programmeWeekTargetKm(programme, 2), closeTo(13.5, 0.01));
    expect(fit.programmeAdaptive['p-run-adapt']!['history']['0']['met'], isFalse);
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.9, 0.001));
    expect(fit.latestProgrammeRunAdaptation('p-run-adapt'), (week: 1, met: false));

    // Week 1 met: 20 km vs 19.8 -> scale recovers to 0.945.
    useRuns([
      runAt('w0', DateTime(2026, 11, 3), 10),
      runAt('w1', DateTime(2026, 11, 10), 20),
    ]);
    fit.syncRunningBlock(now: DateTime(2026, 11, 16));
    programme = fit.programmeById('p-run-adapt')!;
    expect(fit.programmeAdaptive['p-run-adapt']!['history']['1']['met'], isTrue);
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.945, 0.001));
    expect(fit.latestProgrammeRunAdaptation('p-run-adapt'), (week: 2, met: true));
    expect(fit.programmeWeekTargetKm(programme, 2), closeTo(14.2, 0.01));
    expect(fit.programmeWeekTargetKm(programme, 3), closeTo(22.7, 0.01));

    // Week 2 Recovery: an unrun recovery week does not penalize the scale.
    fit.syncRunningBlock(now: DateTime(2026, 11, 23));
    programme = fit.programmeById('p-run-adapt')!;
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.945, 0.001));
    expect(fit.programmeAdaptive['p-run-adapt']!['history']['2']['phase'], 'Recovery');
    expect(fit.programmeWeekTargetKm(programme, 3), closeTo(22.7, 0.01));

    // Week 3 Build missed: scales future down further.
    useRuns([
      runAt('w0', DateTime(2026, 11, 3), 10),
      runAt('w1', DateTime(2026, 11, 10), 20),
      runAt('w3', DateTime(2026, 11, 24), 5),
    ]);
    fit.syncRunningBlock(now: DateTime(2026, 11, 30));
    programme = fit.programmeById('p-run-adapt')!;
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.851, 0.002));
    expect(fit.programmeWeekTargetKm(programme, 4), closeTo(10.2, 0.1));

    // Week 4 Taper: skipped by scale logic even when unrun.
    fit.syncRunningBlock(now: DateTime(2026, 12, 7));
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.851, 0.002));
    expect(fit.programmeAdaptive['p-run-adapt']!['history']['4']['phase'], 'Taper');

    fit.persistNow();
    fit.loadFromStore();
    expect(fit.programmeAdaptive['p-run-adapt']!['scale'], closeTo(0.851, 0.002));
    expect(fit.programmeAdaptive['p-run-adapt']!['history'], hasLength(5));
    expect(fit.programmeWeekTargetKm(fit.programmeById('p-run-adapt')!, 4), closeTo(10.2, 0.1));

    // Removing the active programme restores the legacy Running block.
    fit.setActiveProgramme(null);
    expect(fit.hasRunningGoal, isTrue);
    expect(fit.weeklyRunTargetKm, isNotNull);
  });

  testWidgets('Today and programme surfaces show the adaptive weekly target and progress', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    fit.toggleDiscipline('run');
    fit.setAdaptive(true);
    useRuns(const []);
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    fit.saveProgramme(Programme(
      id: 'p-run-ui',
      name: 'Run UI block',
      startDate: start,
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20, days: {
          1: [ProgrammeSlot.run('run-x')],
        }),
        ProgrammeWeek(phase: 'Build', targetKm: 23),
      ],
    ));
    fit.setActiveProgramme('p-run-ui');
    final programme = fit.programmeById('p-run-ui')!;
    expect(fit.activeProgrammeRunTargetKm(now: start), 20);
    expect(fit.activeProgrammeRunNextKm(now: start), 23);
    expect(fit.activeProgrammeRunWeekNumber(now: start), 1);
    expect(fit.programmeWeekTargetKm(programme, 0), 20);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: ProgrammeTodayCard(now: start)),
    ));
    await settle(tester);
    expect(find.byKey(const ValueKey('programme-run-target')), findsOneWidget);
    expect(find.text('0.0 / 20.0 ${t.runKm}'), findsOneWidget);
    expect(find.textContaining('23.0'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    expect(find.byKey(const ValueKey('programme-week-target')), findsOneWidget);
    expect(find.textContaining('0.0 / 20.0 ${t.runKm}'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
