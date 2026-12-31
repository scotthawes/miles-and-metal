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
  late String bench;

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

  ProgrammeSlot liftSlot(String routineId) => ProgrammeSlot.routine(
        routineId,
        plannedOverrides: {
          bench: [
            for (var i = 0; i < 3; i++) const PlannedSet(reps: 8, weightKg: 60),
          ],
        },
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

  test('programme run scale applies during an active programme even with adaptive off', () {
    fit.toggleDiscipline('run');
    // Adaptive toggle left OFF (default) — the programme rules must still run.
    expect(fit.adaptiveOn, isFalse);
    useRuns(const []);
    final start = DateTime(2026, 11, 2);
    fit.saveProgramme(Programme(
      id: 'p-fixed-run',
      name: 'Run block',
      startDate: start,
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20),
        ProgrammeWeek(phase: 'Base', targetKm: 22),
      ],
    ));
    fit.setActiveProgramme('p-fixed-run');

    useRuns([runAt('w0', DateTime(2026, 11, 3), 10)]); // week 0 missed
    fit.syncRunningBlock(now: DateTime(2026, 11, 9));

    final programme = fit.programmeById('p-fixed-run')!;
    expect(fit.programmeWeekTargetKm(programme, 1), closeTo(19.8, 0.01),
        reason: 'met/missed programme scale follows programme rules without the user toggle');
  });

  test('programme lifts adapt during an active programme even with adaptive off and exercise opted out', () {
    fit.setAdaptive(false);
    fit.toggleAdaptiveOptOut(bench);
    final routine = liftRoutine();
    fit.saveProgramme(Programme(
      id: 'p-fixed-lift',
      name: 'Lift block',
      startDate: DateTime(2026, 12, 28),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [liftSlot(routine.id)],
        }),
        ProgrammeWeek(phase: 'Build', days: {
          1: [liftSlot(routine.id)],
        }),
      ],
    ));
    fit.setActiveProgramme('p-fixed-lift');
    const ref = ProgrammeSlotRef(programmeId: 'p-fixed-lift', weekIndex: 0, weekday: 1, slotIndex: 0);

    finishLift(routine, ref, 8);

    expect(fit.routineById(routine.id)!.plan[bench]!.first.reps, 9,
        reason: 'programme lift adaptation is not gated by the user adaptive toggle');
    expect(
      fit.programmeById('p-fixed-lift')!.weeks[1].days[1]!.single.plannedOverrides[bench]!.first.reps,
      9,
      reason: 'future programme slot inherits the programme-adapted target despite opt-out',
    );
  });

  test('off-programme adaptive behaviour is unchanged: toggle off means no lift adaptation', () {
    fit.setAdaptive(false);
    final routine = liftRoutine();
    final entry = LoggedSession(
      DateTime(2026, 12, 29, 12),
      1800,
      [
        LoggedExercise(bench, 'Bench Press', 'chest', [
          for (var i = 0; i < 3; i++) LoggedSet(8, 60),
        ], targetReps: 8, targetWeight: 60),
      ],
      routineId: routine.id,
    );
    fit.applyAdaptive(entry);
    expect(fit.routineById(routine.id)!.plan[bench]!.first.reps, 8,
        reason: 'legacy/manual lifting keeps the user toggle');
  });

  testWidgets('settings hides adaptive toggle and opt-out row while a programme is active', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final routine = liftRoutine();
    fit.saveProgramme(Programme(
      id: 'p-fixed-ui',
      name: 'UI block',
      startDate: DateTime(2026, 12, 28),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [liftSlot(routine.id)],
        }),
      ],
    ));
    fit.setActiveProgramme('p-fixed-ui');
    fit.pushRoute('preferences/training');
    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(t.adaptiveSetting));
    expect(find.text(t.adaptiveSetting), findsNothing,
        reason: 'no user adaptive toggle during an active programme');
    expect(find.text(t.adaptiveOptOutTitle), findsNothing,
        reason: 'no per-exercise opt-out row during an active programme');
    expect(find.text(t.autoProgressSetting), findsNothing,
        reason: 'manual progression choice is not offered over programme adaptation');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
