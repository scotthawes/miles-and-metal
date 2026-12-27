import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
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
    setAppLanguage('en');
    bench = fit.matchExerciseByName('Barbell Bench Press')!.id;
  });

  Future<void> pumpTraining(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    fit.onboarded = true;
    fit.pushRoute('preferences/training');
    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
  }

  /// Lets the debounced settings write fire before the tree goes away.
  Future<void> flushPersist(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  String routineWith(List<String> ids) {
    final id = fit.createRoutine('Fuerza');
    for (final ex in ids) {
      fit.toggleRoutineExercise(id, ex);
    }
    return id;
  }

  test('the switch and the opt-out survive a reload', () {
    fit.setAdaptive(true);
    fit.toggleAdaptiveOptOut(bench);
    fit.persistNow();

    fit.loadFromStore();

    expect(fit.adaptiveOn, isTrue);
    expect(fit.adaptiveOptOut, {bench});
  });

  test('the auto-progress setting comes back untouched when adaptive is switched off', () {
    fit.setAutoProgress('reps');
    fit.setAdaptive(true);
    fit.setAdaptive(false);

    expect(fit.autoProgress, 'reps');
  });

  test('the opt-out offers only the routine exercises that lift', () {
    routineWith([bench, 'rowing']);

    expect(fit.adaptiveCandidates, [bench], reason: 'a cardio exercise has no target to advance');
  });

  testWidgets('the switch hides the auto-progress row and brings it back', (tester) async {
    await pumpTraining(tester);
    await tester.ensureVisible(find.text(t.adaptiveSetting));

    expect(find.text(t.autoProgressSetting), findsOneWidget);

    await tester.tap(find.text(t.adaptiveSetting));
    await tester.pumpAndSettle();

    expect(fit.adaptiveOn, isTrue);
    expect(find.text(t.autoProgressSetting), findsNothing, reason: 'one engine at a time');
    expect(find.text(t.adaptiveOptOutTitle), findsOneWidget);

    await tester.ensureVisible(find.text(t.adaptiveSetting));
    await tester.tap(find.text(t.adaptiveSetting));
    await tester.pumpAndSettle();

    expect(fit.adaptiveOn, isFalse);
    expect(find.text(t.autoProgressSetting), findsOneWidget);
    expect(find.text(t.adaptiveOptOutTitle), findsNothing);
    await flushPersist(tester);
  });

  testWidgets('a runner is asked for the weekly target once when adaptive is switched on', (tester) async {
    fit.toggleDiscipline('run');
    await pumpTraining(tester);
    await tester.ensureVisible(find.text(t.adaptiveSetting));
    await tester.tap(find.text(t.adaptiveSetting));
    await tester.pumpAndSettle();

    expect(fit.runGoalAsked, isTrue);
    expect(find.text(t.runGoalSet), findsOneWidget);
    await tester.enterText(find.byType(TextField), '25');
    await tester.tap(find.text(t.save));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 700));
    expect(fit.weeklyRunTargetKm, 25);

    await tester.ensureVisible(find.text(t.adaptiveSetting));
    await tester.tap(find.text(t.adaptiveSetting));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(t.adaptiveSetting));
    await tester.tap(find.text(t.adaptiveSetting));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing, reason: 'the target is asked once');
    expect(fit.weeklyRunTargetKm, 25);
    await flushPersist(tester);
  });

  testWidgets('the opt-out list offers the routine lift exercises', (tester) async {
    routineWith([bench, 'rowing']);
    fit.setAdaptive(true);
    await pumpTraining(tester);

    await tester.ensureVisible(find.text(t.adaptiveOptOutTitle));
    await tester.tap(find.text(t.adaptiveOptOutTitle));
    await tester.pumpAndSettle();

    final name = t.catalogName(bench, fit.exerciseById(bench)!.name);
    expect(find.text(name), findsOneWidget);
    expect(find.text('Rowing Machine'), findsNothing, reason: 'a cardio exercise has no target to advance');

    await tester.tap(find.text(name));
    await tester.pumpAndSettle();

    expect(fit.adaptiveOptOut, {bench});
    await flushPersist(tester);
  });

  testWidgets('an empty opt-out list says how to fill it', (tester) async {
    fit.setAdaptive(true);
    await pumpTraining(tester);

    await tester.ensureVisible(find.text(t.adaptiveOptOutTitle));
    await tester.tap(find.text(t.adaptiveOptOutTitle));
    await tester.pumpAndSettle();

    expect(find.text(t.adaptiveOptOutEmpty), findsOneWidget);
    await flushPersist(tester);
  });
}
