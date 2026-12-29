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
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrainingLog previousLog;

  Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester, 12);
  }

  Future<void> pumpProgrammes(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
  }

  int familyCardCount(WidgetTester tester) => tester
      .widgetList(find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> && key.value.startsWith('programme-family-');
      }))
      .length;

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

  testWidgets('no active plan starts from a simple choose-a-plan screen with compact family cards', (tester) async {
    await pumpProgrammes(tester);

    expect(find.byKey(const ValueKey('programme-start-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-choose-plan')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-active-card')), findsNothing);
    expect(find.byKey(const ValueKey('programme-tab-plan')), findsNothing);
    expect(familyCardCount(tester), 0);

    await tapVisible(tester, find.byKey(const ValueKey('programme-choose-plan')));
    expect(find.text(t.programmeChoosePlan), findsOneWidget);
    expect(find.text(t.programmeSwitchHint), findsNothing);
    expect(find.byKey(const ValueKey('programme-goal-strength')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-goal-running')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-goal-hybrid')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-distance-generalBase')), findsNothing);
    expect(find.byKey(const ValueKey('programme-family-gym-fullbody')), findsOneWidget);
    expect(familyCardCount(tester), 3);
    expect(find.byKey(const ValueKey('programme-show-all')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('programme-show-all')));
    expect(familyCardCount(tester), 14);

    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-hybrid')));
    expect(find.byKey(const ValueKey('programme-family-research-80-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-3q2l')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-2q')), findsOneWidget);
    expect(familyCardCount(tester), 3);
    expect(find.byKey(const ValueKey('programme-show-all')), findsNothing);
    expect(find.text('Best for building aerobic volume with mostly easy miles.'), findsOneWidget);
    expect(find.text(t.programmeDaysPerWeekRange(3, 6)), findsWidgets);
    expect(find.byKey(const ValueKey('programme-distance-fiveK')), findsOneWidget);
    // Long descriptions and source notes stay out of the browse cards.
    expect(find.textContaining('80/20 Endurance'), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-running')));
    expect(find.byKey(const ValueKey('programme-family-research-80-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-2q')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-family-research-3q2l')), findsNothing);
    expect(familyCardCount(tester), 2);
    expect(find.byKey(const ValueKey('programme-distance-fiveK')), findsOneWidget);
    // Base ranks 80/20 first; 5K ranks 2Q first.
    final base8020 = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-80-20'))).dy;
    final base2q = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-2q'))).dy;
    expect(base8020, lessThan(base2q));
    await tapVisible(tester, find.byKey(const ValueKey('programme-distance-fiveK')));
    final fiveK2q = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-2q'))).dy;
    final fiveK8020 = tester.getTopLeft(find.byKey(const ValueKey('programme-family-research-80-20'))).dy;
    expect(fiveK2q, lessThan(fiveK8020));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('active plan shows a compact summary and saved plans stay reachable through switch', (tester) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    fit.saveProgramme(Programme(
      id: 'p-active',
      name: 'Autumn plan',
      familyId: 'research-80-20',
      startDate: start,
      weeks: [
        ProgrammeWeek(phase: 'Base', targetKm: 20, days: {
          start.weekday: [const ProgrammeSlot.run('run-x')],
        }),
        const ProgrammeWeek(phase: 'Build', targetKm: 23),
      ],
    ));
    fit.saveProgramme(const Programme(
      id: 'p-saved',
      name: 'Saved alternative',
      startDate: null,
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [ProgrammeSlot.run('run-x')],
        }),
      ],
    ));
    fit.setActiveProgramme('p-active');

    await pumpProgrammes(tester);
    expect(find.byKey(const ValueKey('programme-active-card')), findsOneWidget);
    expect(find.text('Autumn plan'), findsOneWidget);
    expect(find.textContaining(t.programmeWeekOf(1, 2)), findsOneWidget);
    expect(find.textContaining(t.programmeActivePlan.toUpperCase()), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-week-target')), findsOneWidget);
    expect(find.textContaining('0.0 / 20.0 ${t.runKm}'), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-today-row')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-view-schedule')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-event-note')), findsNothing);
    expect(find.byKey(const ValueKey('programme-adaptation-note')), findsNothing);
    expect(familyCardCount(tester), 0);

    await tapVisible(tester, find.byKey(const ValueKey('programme-overflow')));
    expect(find.byKey(const ValueKey('programme-menu-switch')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-menu-new')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-menu-import')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-menu-finish')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('programme-menu-switch')));

    expect(find.text(t.programmeSwitchPlan), findsOneWidget);
    expect(find.text(t.programmeSwitchHint), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-saved-p-saved')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-saved-p-active')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('programme-saved-p-saved')));

    expect(fit.activeProgrammeId, 'p-saved');
    expect(find.text('Saved alternative'), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-active-card')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('programme-view-schedule')));
    expect(fit.route, 'programme-edit');
    expect(fit.editingProgrammeId, 'p-saved');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('finishing a plan early opens completion and done clears the active slot', (tester) async {
    final now = DateTime.now();
    fit.saveProgramme(Programme(
      id: 'p-finish',
      name: 'Finish me',
      startDate: DateTime(now.year, now.month, now.day),
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20, days: {
          1: [ProgrammeSlot.run('run-x')],
        }),
        ProgrammeWeek(phase: 'Build', targetKm: 23),
      ],
    ));
    fit.setActiveProgramme('p-finish');

    await pumpProgrammes(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-overflow')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-menu-finish')));
    expect(find.text(t.programmeFinishTitle), findsOneWidget);
    await tester.tap(find.text(t.programmeFinishPlan).last);
    await settle(tester, 10);

    expect(fit.programmeIsFinished(fit.programmeById('p-finish')!), isTrue);
    expect(fit.activeProgrammeForDay(now), isNull);
    expect(find.byKey(const ValueKey('programme-complete-card')), findsOneWidget);
    expect(find.text(t.programmeComplete.toUpperCase()), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-start-next')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-overflow')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('programme-complete-done')));
    expect(fit.activeProgrammeId, isEmpty);
    expect(find.byKey(const ValueKey('programme-start-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-saved-p-finish')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('a dated plan past its final week shows completion and can start the next plan', (tester) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 21));
    fit.saveProgramme(Programme(
      id: 'p-old',
      name: 'Old block',
      startDate: start,
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20),
        ProgrammeWeek(phase: 'Build', targetKm: 23),
      ],
    ));
    fit.setActiveProgramme('p-old');

    await pumpProgrammes(tester);
    expect(find.byKey(const ValueKey('programme-complete-card')), findsOneWidget);
    expect(find.text('Old block'), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-stat-weeks')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-stat-distance')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('programme-start-next')));
    expect(find.text(t.programmeChoosePlan), findsOneWidget);
    expect(find.text(t.programmeSwitchHint), findsNothing);
    expect(familyCardCount(tester), 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('a repeating weekly plan shows its own summary and has no finish action', (tester) async {
    final now = DateTime.now();
    fit.saveProgramme(Programme(
      id: myWeeklyPlanProgrammeId,
      name: t.myWeeklyPlanName,
      startDate: null,
      weeks: [
        ProgrammeWeek(days: {
          now.weekday: [const ProgrammeSlot.run('run-x')],
        }),
      ],
    ));
    fit.setActiveProgramme(myWeeklyPlanProgrammeId);

    await pumpProgrammes(tester);
    expect(find.byKey(const ValueKey('programme-active-card')), findsOneWidget);
    expect(find.text(t.myWeeklyPlanName), findsOneWidget);
    expect(find.text(t.programmeRepeating), findsOneWidget);
    expect(find.text(t.programmeEditWeeklyPlan), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('programme-overflow')));
    expect(find.byKey(const ValueKey('programme-menu-finish')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  test('completedAt persists and programmeIsFinished covers elapsed dated plans', () {
    final now = DateTime(2026, 12, 28, 12);
    fit.saveProgramme(Programme(
      id: 'p-finish-state',
      name: 'Finish state',
      startDate: DateTime(2026, 12, 1),
      weeks: const [ProgrammeWeek(phase: 'Base')],
    ));
    final programme = fit.programmeById('p-finish-state')!;
    expect(fit.programmeIsFinished(programme, now: now), isTrue);
    expect(fit.programmeIsFinished(programme.copyWith(clearStartDate: true), now: now), isFalse);

    fit.setActiveProgramme('p-finish-state');
    expect(fit.activeProgrammeForDay(DateTime(2026, 12, 1)), isNotNull);
    fit.finishProgramme('p-finish-state', at: now);
    expect(fit.activeProgrammeForDay(DateTime(2026, 12, 1)), isNull);
    fit.persistNow();
    fit.loadFromStore();
    final loaded = fit.programmeById('p-finish-state')!;
    expect(loaded.completedAt, now);
    expect(fit.programmeIsFinished(loaded), isTrue);
    expect(loaded.toJson()['completedAt'], now.toIso8601String());
  });

  testWidgets('active plan surfaces adaptive adjustments and event context when present', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final event = today.add(const Duration(days: 28));
    fit.setAdaptive(true);
    fit.saveProgramme(Programme(
      id: 'p-context',
      name: 'Context plan',
      startDate: today,
      setup: {'eventDate': programmeDayString(event)},
      weeks: const [
        ProgrammeWeek(phase: 'Base', targetKm: 20),
        ProgrammeWeek(phase: 'Build', targetKm: 22),
      ],
    ));
    fit.setActiveProgramme('p-context');
    fit.setProgrammeAdaptiveState('p-context', {
      'scale': 0.9,
      'evaluatedThrough': 0,
      'history': {
        '0': {'phase': 'Base', 'target': 20, 'actual': 10, 'met': false, 'adjusted': true, 'scale': 0.9},
      },
      'liftAdjusted': {'week': 1, 'exercises': 1},
    });

    await pumpProgrammes(tester);
    expect(find.byKey(const ValueKey('programme-event-note')), findsOneWidget);
    expect(find.textContaining(t.programmeEventOn(t.longDate(event))), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-adaptation-note')), findsOneWidget);
    expect(find.text(t.programmeAdaptedRunBack(1)), findsOneWidget);
    expect(find.text(t.programmeAdaptedLift(1)), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard shows core choices up front, hides more options, previews compactly and starts the plan', (tester) async {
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

    await pumpProgrammes(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-choose-plan')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-hybrid')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-research-80-20')));
    await settle(tester, 8);

    expect(find.text(t.programmeWizardTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-history-hint')), findsOneWidget);
    expect(find.text(t.programmePrefilledHint), findsOneWidget);
    // Core choices are visible; advanced fields are hidden until requested.
    expect(find.byKey(const ValueKey('wizard-goal-hybrid')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-level-advanced')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-days-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-more-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-setup-footer')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-weekly-km')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-race-minutes')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-start-date')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-event-date')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('wizard-more-toggle')));
    expect(find.byKey(const ValueKey('wizard-more-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-weekly-km')), findsOneWidget);
    final weeklyField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-weekly-km')));
    expect(weeklyField.controller!.text, isNotEmpty);
    final raceMinField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-race-minutes')));
    final raceDistField = tester.widget<TextField>(find.byKey(const ValueKey('wizard-race-distance')));
    expect(raceMinField.controller!.text, '40');
    expect(raceDistField.controller!.text, '8');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('wizard-event-date')),
        matching: find.text(t.programmeNone),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('wizard-start-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-race-pace')), findsOneWidget);
    expect(find.text(t.programmeRacePace('5:00')), findsOneWidget);

    // Edit setup values (upfront and advanced).
    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '25');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-goal-hybrid')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-level-advanced')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-days-5')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-max-60')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-equipment-home')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-long-7')));
    await tapVisible(tester, find.byKey(const ValueKey('wizard-event-date')));
    await settle(tester, 6);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester, 10);
    expect(find.byKey(const ValueKey('wizard-event-clear')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));

    expect(find.text(t.programmePreviewAction), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-preview-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-event-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-phase-overview')), findsOneWidget);
    expect(find.text(t.programmeTrainingSuggestion), findsOneWidget);
    expect(find.textContaining('Base'), findsWidgets);
    expect(find.byKey(const ValueKey('wizard-regenerate')), findsNothing);
    expect(fit.programmes, isEmpty, reason: 'preview does not save yet');

    // Only week 1 is shown first; extra weeks stay behind Show all.
    expect(find.byKey(const ValueKey('wizard-week-session-0-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-week-1')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-show-weeks')));
    expect(find.byKey(const ValueKey('wizard-week-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-week-toggle-1')));
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-week-toggle-1')));
    expect(find.byKey(const ValueKey('wizard-week-session-1-0')), findsNothing);

    // Source notes sit behind About this plan.
    expect(find.byKey(const ValueKey('wizard-source-notes')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-about-toggle')));
    expect(find.byKey(const ValueKey('wizard-source-notes')), findsOneWidget);

    // Footer stays fixed while the plan scrolls.
    final footerTop = tester.getTopLeft(find.byKey(const ValueKey('wizard-footer'))).dy;
    await tester.drag(find.byKey(const ValueKey('programme-wizard-scroll')), const Offset(0, -600));
    await settle(tester, 4);
    expect(tester.getTopLeft(find.byKey(const ValueKey('wizard-footer'))).dy, footerTop);
    expect(find.byKey(const ValueKey('wizard-save')).hitTestable(), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('wizard-edit')));
    expect(find.text(t.programmeWizardTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-weekly-km')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-more-toggle')));
    final weeklyAfterEdit = tester.widget<TextField>(find.byKey(const ValueKey('wizard-weekly-km')));
    expect(weeklyAfterEdit.controller!.text, '25');

    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeStartPlan), findsOneWidget);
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
    expect(saved.eventDate, isNotNull);
    expect(find.byKey(const ValueKey('programme-active-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-event-note')), findsOneWidget);
    expect(find.textContaining('80/20'), findsWidgets);
    expect(find.text(t.programmeSavedToast), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard validation reports invalid numbers and no available days inside more options', (tester) async {
    await pumpProgrammes(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-choose-plan')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-gym-fullbody')));
    await settle(tester, 8);
    expect(find.byKey(const ValueKey('wizard-weekly-km')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-more-toggle')));

    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '1..2');
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeInvalidNumbers), findsOneWidget);
    expect(find.text(t.programmeWizardTitle), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('wizard-weekly-km')), '20');
    for (var day = 1; day <= 7; day++) {
      final key = ValueKey('wizard-available-$day');
      final pill = tester.widget<Pill>(find.byKey(key));
      if (pill.bg == const Color(0xFFFFFFFF)) {
        await tester.ensureVisible(find.byKey(key));
        await tester.pump();
        await tester.tap(find.byKey(key));
        await tester.pump();
      }
    }
    await tapVisible(tester, find.byKey(const ValueKey('wizard-preview')));
    expect(find.text(t.programmeNeedDay), findsOneWidget);
    expect(fit.programmes, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('wizard race fields validate as a pair and show derived pace', (tester) async {
    await pumpProgrammes(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-choose-plan')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-goal-running')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-family-research-80-20')));
    await settle(tester, 8);
    expect(find.byKey(const ValueKey('wizard-history-hint')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-race-pace')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('wizard-more-toggle')));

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
