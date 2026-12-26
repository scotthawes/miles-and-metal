
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
    fit.autoAdvance = false;
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
  });

  Routine oneSetEach(List<String> names) {
    final id = fit.createRoutine('Push');
    for (final name in names) {
      final ex = fit.matchExerciseByName(name)!.id;
      fit.toggleRoutineExercise(id, ex);
      fit.bumpRoutineSets(id, ex, -2);
    }
    return fit.routines.firstWhere((r) => r.id == id);
  }

  Future<void> wait(Duration d) => Future<void>.delayed(d + const Duration(milliseconds: 200));

  test('warm-up sets do not block auto-finish', () async {
    fit.autoAdvance = true;
    fit.startRoutine(oneSetEach(['Barbell Bench Press']));
    fit.endCountdown();
    fit.addWarmupSets(0);
    expect(fit.hasWarmup(0), isTrue);
    final sets = fit.session!.exercises.single.sets;
    final working = sets.lastIndexWhere((st) => st.counts);
    expect(working, greaterThanOrEqualTo(0));

    fit.toggleSet(0, working);
    await wait(WorkoutState.finishDelay);
    expect(fit.isSessionComplete, isTrue);
  });

  test('no rest starts after the final working set', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press']));
    fit.endCountdown();
    fit.toggleSet(0, 0);
    expect(fit.session!.restEndsAt, isNull);
    expect(fit.session!.restRemaining, isNull);
  });

  test('unticking a set cancels its rest timer', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.toggleSet(0, 0);
    expect(fit.session!.restEndsAt, isNotNull);
    fit.toggleSet(0, 0);
    expect(fit.session!.restEndsAt, isNull);
    expect(fit.session!.restRemaining, isNull);
  });

  test('a zero rest does not leave a rest or alarm behind', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.setSetRest(0, 0, 0);
    fit.toggleSet(0, 0);
    expect(fit.session!.restEndsAt, isNull);
    expect(fit.session!.restRemaining, isNull);
  });

  test('auto-advance waits for the RPE instead of racing it', () async {
    fit.autoAdvance = true;
    fit.setEffortMode('rpe');
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.toggleSet(0, 0);
    await wait(WorkoutState.effortDelay);
    expect(fit.session!.currentIndex, 0);

    fit.setSessionRpe(0, 0, 8);
    await wait(WorkoutState.advanceDelay);
    expect(fit.session!.currentIndex, 1);

    fit.toggleSet(1, 0);
    await wait(WorkoutState.effortDelay);
    expect(fit.isSessionComplete, isFalse);
    fit.setSessionRpe(1, 0, 8);
    await wait(WorkoutState.finishDelay);
    expect(fit.isSessionComplete, isTrue);
  });

  test('moving exercise stops a running hold timer', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.startHold(0, 0);
    expect(fit.holding, isTrue);
    fit.nextExercise();
    expect(fit.holding, isFalse);
    expect(fit.holdEx, -1);
  });

  test('removing an exercise stops a running hold timer', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.startHold(0, 0);
    expect(fit.holding, isTrue);
    fit.removeSessionExercise(1);
    expect(fit.holding, isFalse);
    expect(fit.holdEx, -1);
  });

  test('duplicating a set keeps its rest and note', () {
    fit.startRoutine(oneSetEach(['Barbell Bench Press', 'Barbell Squat']));
    fit.endCountdown();
    fit.setSetRest(0, 0, 55);
    fit.setSetNote(0, 0, 'paused reps');
    final copy = fit.duplicateSet(0, 0)!;
    expect(copy.rest, 55);
    expect(copy.note, 'paused reps');
    expect(copy.done, isFalse);
  });
}
