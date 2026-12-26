import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String bench;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
    fit.autoAdvance = false;
    bench = fit.matchExerciseByName('Barbell Bench Press')!.id;
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
  });

  Routine routineWith(List<String> ids) {
    final id = fit.createRoutine('Fuerza');
    for (final ex in ids) {
      fit.toggleRoutineExercise(id, ex);
    }
    return fit.routines.firstWhere((r) => r.id == id);
  }

  void prescribe(Routine r, String exId, int reps, double kg, {int sets = 3}) {
    fit.setPlannedSets(r.id, exId, [for (var i = 0; i < sets; i++) PlannedSet(reps: reps, weightKg: kg)]);
  }

  void lift(Routine r, int reps) {
    fit.startRoutine(r);
    fit.endCountdown();
    final ex = fit.session!.exercises.first;
    final count = ex.sets.where((s) => s.counts).length;
    for (var i = 0; i < count; i++) {
      fit.setSessionReps(0, i, reps);
      fit.toggleSet(0, i);
    }
    fit.finishSession();
    fit.saveAndExit();
  }

  List<PlannedSet> target(String routineId) => fit.plannedSets(fit.routineById(routineId)!, bench);

  test('a session at the target advances the routine by a rep', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);

    expect(target(r.id).every((p) => p.reps == 9), isTrue);
    expect(target(r.id).every((p) => p.weightKg == 60), isTrue);
  });

  test('the prescription rides with the saved session', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);

    final ex = fit.sessions.last.exercises.first;
    expect(ex.targetReps, 8);
    expect(ex.targetWeight, 60);
    expect(ex.workingSets.every((s) => s.reps == 8), isTrue);
  });

  test('the ceiling adds a step and returns the reps to the base', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);
    lift(r, 9);
    lift(r, 10);

    expect(target(r.id).first.reps, 8);
    expect(target(r.id).first.weightKg, 62.5);
  });

  test('a miss holds, a third miss deloads a tenth', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 7);
    expect(target(r.id).first.reps, 8);
    expect(target(r.id).first.weightKg, 60);
    lift(r, 7);
    expect(target(r.id).first.weightKg, 60);
    lift(r, 7);
    expect(target(r.id).first.weightKg, 55);
  });

  test('the session that advanced the target is not held against the new one', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);
    lift(r, 8);

    expect(target(r.id).first.reps, 9);
    expect(target(r.id).first.weightKg, 60);
  });

  test('an opted-out exercise leaves the routine alone', () {
    fit.setAdaptive(true);
    fit.toggleAdaptiveOptOut(bench);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);

    expect(target(r.id).first.reps, 8);
  });

  test('the switch off leaves the routine alone', () {
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    lift(r, 8);

    expect(target(r.id).first.reps, 8);
  });

  test('a session with no routine changes nothing', () {
    fit.setAdaptive(true);
    fit.togglePick(bench);
    fit.startSession();
    fit.endCountdown();
    final i = fit.session!.exercises.indexWhere((e) => e.id == bench);
    fit.setSessionReps(i, 0, 8);
    fit.toggleSet(i, 0);
    fit.finishSession();
    fit.saveAndExit();

    expect(fit.routines, isEmpty);
    expect(fit.sessions.last.exercises.firstWhere((e) => e.id == bench).targetReps, 10);
  });

  test('a deload week does not move the target', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);

    fit.startRoutine(r);
    fit.endCountdown();
    fit.toggleSet(0, 0);
    fit.session!.deload = true;
    fit.finishSession();
    fit.saveAndExit();

    expect(target(r.id).first.reps, 8);
  });

  test('the plan and the phase survive a reload', () {
    fit.setAdaptive(true);
    final r = routineWith([bench]);
    prescribe(r, bench, 8, 60);
    lift(r, 8);
    fit.persistNow();
    final id = r.id;

    fit.loadFromStore();

    expect(fit.adaptiveOn, isTrue);
    expect(fit.adaptivePhase[bench], 8);
    expect(fit.plannedSets(fit.routineById(id)!, bench).first.reps, 9);
  });
}
