import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() async {
    if (fit.session != null) fit.saveAndExit();
  });

  void routineWith(String id, {int sets = 3}) {
    final rid = fit.createRoutine('Push');
    fit.toggleRoutineExercise(rid, id);
    fit.bumpRoutineSets(rid, id, sets - 3);
    fit.startRoutine(fit.routines.firstWhere((r) => r.id == rid));
    fit.endCountdown();
  }

  test('a routine session label matches the saved target', () {
    final bench = fit.matchExerciseByName('Barbell Bench Press')!.id;
    routineWith(bench);
    final ex = fit.currentExercise!;
    final label = fit.sessionTargetLabel(ex);
    expect(label, isNotNull);
    expect(label, contains('${ex.targetReps}'));
    expect(label, contains('kg'));

    fit.toggleSet(0, 0);
    fit.finishSession();
    final saved = fit.filedSession!.exercises.single;
    expect(saved.targetReps, ex.targetReps);
    expect(saved.targetWeight, ex.targetWeight);
  });

  test('bodyweight shows reps only and timed/cardio show nothing', () {
    final body = fit.allExercises.firstWhere(
        (e) => fit.isRepsOnly(e.id) && fit.modeOf(e.id).isEmpty && !fit.isAssisted(e.id));
    routineWith(body.id);
    expect(fit.sessionTargetLabel(fit.currentExercise!), endsWith('reps'));
    fit.saveAndExit();

    final timed = fit.allExercises.firstWhere((e) => fit.modeOf(e.id) == 'time');
    routineWith(timed.id);
    expect(fit.sessionTargetLabel(fit.currentExercise!), isNull);
    fit.saveAndExit();

    final cardio = fit.allExercises.firstWhere((e) => fit.modeOf(e.id) == 'cardio');
    routineWith(cardio.id);
    expect(fit.sessionTargetLabel(fit.currentExercise!), isNull);
  });

  test('a session that did not start from a routine shows no target', () {
    fit.startWorkout(['chest']);
    fit.trainContinue();
    fit.startSession();
    expect(fit.session, isNotNull);
    expect(fit.sessionTargetLabel(fit.currentExercise!), isNull);
  });

  testWidgets('the session header shows the routine target', (tester) async {
    final bench = fit.matchExerciseByName('Barbell Bench Press')!.id;
    routineWith(bench);
    final label = fit.sessionTargetLabel(fit.currentExercise!)!;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    expect(find.text('${t.sessionTarget} · $label'), findsOneWidget);
    fit.saveAndExit();
    await tester.pump();
  });
}
