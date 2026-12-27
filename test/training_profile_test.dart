import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/training_profile_sheet.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  test('the app starts as a lifter building strength', () {
    expect(fit.disciplines, {'lift'});
    expect(fit.aim, 'strength');
    expect(fit.trainsLift, isTrue);
    expect(fit.trainsDistance, isFalse);
  });

  test('the last activity cannot be removed', () {
    fit.toggleDiscipline('lift');
    expect(fit.disciplines, {'lift'});
  });

  test('a runner can lead with distance and leave strength off the hero', () {
    fit.toggleDiscipline('run');
    fit.setAim('distance');

    expect(fit.leadsWithDistance, isTrue);
    expect(fit.showsStrength, isFalse);
    expect(fit.showsDistance, isTrue);
  });

  test('removing the activity an aim needs moves the aim', () {
    fit.toggleDiscipline('run');
    fit.setAim('distance');
    fit.toggleDiscipline('run');

    expect(fit.disciplines, {'lift'});
    expect(fit.aim, 'strength');
  });

  test('both needs both disciplines', () {
    fit.setAim('both');
    expect(fit.aim, 'strength');

    fit.toggleDiscipline('run');
    fit.setAim('both');
    expect(fit.leadsWithBoth, isTrue);

    fit.toggleDiscipline('lift');
    expect(fit.aim, 'distance');
  });

  test('general health is always available', () {
    fit.setAim('health');
    expect(fit.leadsWithHealth, isTrue);
  });

  test('the profile survives a reload', () {
    fit.toggleDiscipline('run');
    fit.toggleDiscipline('ride');
    fit.setAim('both');
    fit.persistNow();

    fit.loadFromStore();

    expect(fit.disciplines, {'lift', 'run', 'ride'});
    expect(fit.aim, 'both');
  });

  testWidgets('a distance-led home shows the week and no muscle focus', (tester) async {
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.setAim('distance');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    expect(find.text(t.thisWeek.toUpperCase()), findsWidgets);
    expect(find.text(t.todaysFocus.toUpperCase()), findsNothing);
  });

  testWidgets('a lifter still sees the focus', (tester) async {
    fit.onboarded = true;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    expect(find.text(t.todaysFocus.toUpperCase()), findsWidgets);
  });

  testWidgets('a health aim leads with consistency and hides the muscle focus', (tester) async {
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.setAim('health');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    expect(find.text(t.goalDaysShort(fit.daysDoneThisWeek, fit.weeklyTarget)), findsWidgets);
    expect(find.text(t.todaysFocus.toUpperCase()), findsNothing);
    expect(find.text(titleCase(t.startWorkout)), findsOneWidget);
    expect(find.text(titleCase(t.runStartTitle)), findsOneWidget);
  });

  testWidgets('a runner-only profile gets run starts and no strength templates', (tester) async {
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.toggleDiscipline('lift');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    expect(find.text(titleCase(t.runStartTitle)), findsWidgets);
    expect(find.text(titleCase(t.startWorkout)), findsNothing);

    fit.goRoutines();
    await tester.pumpAndSettle();
    expect(find.text(t.templates), findsNothing);
  });

  testWidgets('a lifter-only profile gets no run starts', (tester) async {
    fit.onboarded = true;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    expect(find.text(titleCase(t.startWorkout)), findsWidgets);
    expect(find.text(titleCase(t.runStartTitle)), findsNothing);

    fit.goRoutines();
    await tester.pumpAndSettle();
    expect(find.text(t.templates), findsWidgets);
  });

  testWidgets('a hybrid profile gets both starts and templates', (tester) async {
    fit.onboarded = true;
    fit.toggleDiscipline('run');
    fit.setAim('both');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();
    expect(find.text(titleCase(t.startWorkout)), findsWidgets);
    expect(find.text(titleCase(t.runStartTitle)), findsWidgets);

    fit.goRoutines();
    await tester.pumpAndSettle();
    expect(find.text(t.templates), findsWidgets);
  });

  Widget host(Widget body) => MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: SafeArea(child: body)),
      );

  testWidgets('#18 onboarding step writes disciplines and aim and keeps one discipline', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const TrainingProfileChoices()));
    await tester.tap(find.text(t.trainLifting));
    await tester.pump();
    expect(fit.disciplines, {'lift'}, reason: 'the last discipline cannot be removed');

    await tester.tap(find.text(t.trainRunning));
    await tester.pump();
    await tester.tap(find.text(t.trainAimDistance));
    await tester.pump();
    expect(fit.disciplines, {'lift', 'run'});
    expect(fit.aim, 'distance');
    fit.persistNow();
    await tester.pump();
  });

  testWidgets('#18 the settings sheet writes the same profile state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const TrainingProfileSheet()));
    await tester.tap(find.text(t.trainRunning));
    await tester.pump();
    await tester.tap(find.text(t.trainAimDistance));
    await tester.pump();
    expect(fit.disciplines, {'lift', 'run'});
    expect(fit.aim, 'distance');
    fit.persistNow();
    await tester.pump();
  });
}
