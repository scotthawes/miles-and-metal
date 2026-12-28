import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/programme_today_card.dart';
import 'package:gymmane/screens/programme_screen.dart';
import 'package:gymmane/screens/routines_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrainingLog previousLog;

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester, 4);
  }

  setUp(() async {
    previousLog = TrainingLog.instance;
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    TrainingLog.instance = previousLog;
    if (fit.session != null) fit.saveAndExit();
  });

  testWidgets('programmes screen filters available families by goal and distance', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);

    expect(find.text(t.programmeBrowseFamilies.toUpperCase()), findsOneWidget);
    expect(find.text(t.programmeEmpty), findsNothing);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-80-20')), findsNothing);

    // No saved programmes yet: Browse is the default. My plan shows the empty copy.
    await tapVisible(tester, find.byKey(const ValueKey('programme-tab-plan')));
    expect(find.text(t.programmeEmpty), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('programme-tab-browse')));
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-running')));
    expect(find.byKey(const ValueKey('programme-distance-marathon')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsNothing);
    expect(find.byKey(const ValueKey('programme-family-research-80-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-2q')), findsOneWidget);
    expect(find.textContaining('80/20 Endurance'), findsWidgets);

    await tapVisible(tester, find.byKey(const ValueKey('programme-distance-fiveK')));
    expect(find.byKey(const ValueKey('programme-family-research-2q')), findsOneWidget);
    // 5K ranks 2Q above 80/20.
    final first2q = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-2q'))).dy;
    final first8020 = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-80-20'))).dy;
    expect(first2q, lessThan(first8020));
  });

  testWidgets('programmes screen defaults to My plan when a programme exists and switches tabs', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    fit.saveProgramme(const Programme(
      id: 'p-tabs',
      name: 'Saved plan',
      weeks: [
        ProgrammeWeek(days: {
          1: [ProgrammeSlot.run('run-x')],
        }),
      ],
    ));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);

    expect(find.textContaining('Saved plan'), findsWidgets);
    expect(find.byKey(const ValueKey('programme-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('programme-tab-browse')));
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-edit')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('programme-tab-plan')));
    expect(find.byKey(const ValueKey('programme-edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard prefills history, previews collapsible weeks with sticky footer and saves', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final runs = <RunSummary>[
      RunSummary(
        id: 'r1',
        start: now.subtract(const Duration(days: 1)),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Long',
        distanceM: 8000,
        movingSec: 2400,
      ),
      RunSummary(
        id: 'r2',
        start: now.subtract(const Duration(days: 5)),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Easy',
        distanceM: 7000,
        movingSec: 2200,
      ),
      RunSummary(
        id: 'r3',
        start: now.subtract(const Duration(days: 9)),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Easy',
        distanceM: 6000,
        movingSec: 1900,
      ),
    ];
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      store: RunStore.instance,
      runs: runs,
    );
    for (var i = 1; i <= 8; i++) {
      fit.sessions.add(LoggedSession(now.subtract(Duration(days: i)), 1800, const []));
    }

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-running')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-research-80-20')));

    expect(find.text(t.programmeWizardTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-history-hint')), findsOneWidget);
    expect(find.text(t.programmePrefilledHint), findsOneWidget);
    expect(find.textContaining('Extra'), findsNothing);
    final weeklyField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-weekly-km')));
    expect(weeklyField.controller!.text, isNotEmpty);
    final raceMinField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-race-minutes')));
    final raceDistField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-race-distance')));
    expect(raceMinField.controller!.text, '40');
    expect(raceDistField.controller!.text, '8');
    // Event date empty label is None.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wizard-event-date')),
        matching: find.text(t.programmeNone),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('wizard-start-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-event-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-race-pace')), findsOneWidget);
    expect(find.text(t.programmeRacePace('5:00')), findsOneWidget);

    // Edit setup values.
    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '25');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-goal-hybrid')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-level-advanced')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-max-60')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-equipment-home')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-long-7')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));

    expect(find.text(t.programmePreviewAction), findsOneWidget);
    expect(find.text(t.programmeSaveActivate), findsOneWidget);
    expect(find.textContaining('Advanced'), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-phase-overview')), findsOneWidget);
    expect(find.text(t.programmePhases.toUpperCase()), findsOneWidget);
    expect(find.textContaining('Base'), findsWidgets);
    expect(find.textContaining('Substituted'), findsWidgets);
    // Deterministic Regenerate is gone.
    expect(find.byKey(const ValueKey('wizard-regenerate')), findsNothing);
    final weeksBefore = fit.programmes.length;
    expect(weeksBefore, 0, reason: 'preview does not save yet');

    // Weeks are collapsed except the first; tapping a header expands it.
    expect(find.byKey(const ValueKey('wizard-week-session-0-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-week-toggle-1')));
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-week-toggle-1')));
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsNothing);

    // Footer stays fixed while the plan scrolls.
    final footerTop = tester.getTopLeft(find.byKey(const ValueKey('wizard-footer'))).dy;
    await tester.drag(find.byKey(const ValueKey('programme-wizard-scroll')), const Offset(0, -600));
    await settle(tester, 4);
    expect(tester.getTopLeft(find.byKey(const ValueKey('wizard-footer'))).dy, footerTop);
    expect(find.byKey(const ValueKey('wizard-save')).hitTestable(), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('wizard-edit')));
    expect(find.text(t.programmeWizardTitle), findsOneWidget);
    final weeklyAfterEdit = tester.widget<TextField>(find.byKey(const ValueKey('wizard-weekly-km')));
    expect(weeklyAfterEdit.controller!.text, '25');

    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-save')));
    await settle(tester, 10);

    expect(fit.programmes, hasLength(1));
    final saved = fit.programmes.single;
    expect(fit.activeProgrammeId, saved.id);
    expect(saved.familyId, 'research-80-20');
    expect(saved.level, 'advanced');
    expect(saved.setup['equipment'], 'home');
    expect(saved.setup['maxSessionMinutes'], 60);
    expect(saved.setup['currentWeeklyRunKm'], 25.0);
    expect(saved.weeks, hasLength(8));
    expect(find.textContaining('80/20'), findsWidgets);
    expect(find.byKey(const ValueKey('programme-start-date')), findsOneWidget);
    expect(find.text(t.programmeSavedToast), findsOneWidget);

    // The saved start date is editable from the saved programme detail.
    await tapVisible(tester, find.byKey(const ValueKey('programme-start-date')));
    await settle(tester, 6);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester, 8);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard validation reports invalid numbers and no available days', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-gym-fullbody')));

    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '1..2');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeInvalidNumbers), findsOneWidget);
    expect(find.text(t.programmeWizardTitle), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '20');
    for (var day = 1; day <= 7; day++) {
      await tester.ensureVisible(find.byKey(ValueKey('wizard-available-$day')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('wizard-available-$day')));
      await tester.pump();
    }
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeNeedDay), findsOneWidget);
    expect(fit.programmes, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard race fields validate as a pair and show derived pace', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-running')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-research-80-20')));
    expect(find.byKey(const ValueKey('wizard-history-hint')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-race-pace')), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('wizard-race-minutes')), '40');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeRacePair), findsOneWidget);
    expect(find.text(t.programmeWizardTitle), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('wizard-race-distance')), '8');
    await settle(tester, 2);
    expect(find.byKey(const ValueKey('wizard-race-pace')), findsOneWidget);
    expect(find.text(t.programmeRacePace('5:00')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('wizard-race-minutes')), '0');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeRacePositive), findsOneWidget);
    expect(fit.programmes, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Routines and Today expose the Programmes entry', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: RoutinesScreen()),
    ));
    await settle(tester);
    expect(find.byKey(const ValueKey('routines-programmes-card')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('routines-programmes-card')));
    expect(fit.route, 'programmes');

    fit.resetRoute('home');
    fit.saveProgramme(const Programme(
      id: 'p-entry',
      name: 'Today plan',
      startDate: null,
      weeks: [
        ProgrammeWeek(days: {
          1: [ProgrammeSlot.run('run-x')],
        }),
      ],
    ));
    fit.setActiveProgramme('p-entry');
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: ProgrammeTodayCard(now: DateTime(2026, 12, 28))),
    ));
    await settle(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-today-open')));
    expect(fit.route, 'programmes');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  test('empty saved programmes still leave the available catalogue usable', () {
    expect(fit.programmes, isEmpty);
    expect(ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.strength), isNotEmpty);
    expect(ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.running), isNotEmpty);
    expect(ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.hybrid), isNotEmpty);
  });
}
