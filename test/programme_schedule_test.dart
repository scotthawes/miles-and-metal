import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/intervals/interval_import.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/programmes/programme_import.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';
import 'package:gymmane/runs/run_controller.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/programme_slot_card.dart';
import 'package:gymmane/runs/ui/programme_today_card.dart';
import 'package:gymmane/runs/ui/run_start_sheet.dart';
import 'package:gymmane/screens/home_screen.dart';
import 'package:gymmane/screens/programme_editor_screen.dart';
import 'package:gymmane/screens/programme_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopLocation implements LocationSource {
  @override
  Stream<GeoFix> get fixes => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final starter = File('docs/plans/running/import-pack/starter-programme.json').readAsStringSync();

  String importStarter() {
    fit.applyPlan(parsePlan(starter));
    for (final template in parseIntervalTemplates(starter)) {
      fit.saveIntervalTemplate(template);
    }
    fit.applyProgrammes(parseProgrammes(starter));
    return fit.programmes.single.id;
  }

  String addLift(String name) {
    final id = fit.createRoutine(name);
    for (final ex in fit.allExercises.take(2)) {
      fit.toggleRoutineExercise(id, ex.id);
    }
    return id;
  }

  void addRunTemplate({String id = 't-run', String name = 'Easy + strides'}) {
    fit.saveIntervalTemplate(IntervalTemplate(
      id: id,
      name: name,
      purpose: RunSessionPurpose.easy,
      notes: 'Relaxed and conversational',
      blocks: const [
        IntervalBlock(steps: [
          IntervalStep(kind: IntervalKind.work, seconds: 1800, target: StepTarget(racePace: RacePace.easy)),
        ]),
      ],
    ));
  }

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    fit.voiceCoach = false;
    RunSetup.reset();
    setAppLanguage('en');
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
    RunSetup.reset();
  });

  test('current week and active day respect the programme start date', () {
    final programme = Programme(
      id: 'p-weeks',
      name: 'Autumn block',
      startDate: DateTime(2026, 12, 28),
      weeks: const [
        ProgrammeWeek(phase: 'Base', days: {1: [ProgrammeSlot.run('r1')]}),
        ProgrammeWeek(phase: 'Build', days: {1: [ProgrammeSlot.run('r2')]}),
        ProgrammeWeek(phase: 'Peak', days: {1: [ProgrammeSlot.run('r3')]}),
        ProgrammeWeek(phase: 'Taper', days: {1: [ProgrammeSlot.run('r4')]}),
      ],
    );
    fit.saveProgramme(programme);
    fit.setActiveProgramme('p-weeks');

    expect(fit.programmeCurrentWeekIndex(programme, now: DateTime(2026, 12, 27)), 0);
    expect(fit.programmeCurrentWeekIndex(programme, now: DateTime(2026, 12, 28)), 0);
    expect(fit.programmeCurrentWeekIndex(programme, now: DateTime(2027, 1, 3, 22)), 0);
    expect(fit.programmeCurrentWeekIndex(programme, now: DateTime(2027, 1, 4)), 1);
    expect(fit.programmeCurrentWeekIndex(programme, now: DateTime(2027, 2, 1)), 3,
        reason: 'past the last week clamps to the last week for viewing');

    expect(fit.activeProgrammeForDay(DateTime(2026, 12, 27)), isNull);
    expect(fit.activeProgrammeForDay(DateTime(2026, 12, 28))?.weekIndex, 0);
    expect(fit.activeProgrammeForDay(DateTime(2027, 1, 4))?.weekIndex, 1);
    expect(fit.activeProgrammeForDay(DateTime(2027, 2, 1)), isNull,
        reason: 'a finished programme has no sessions today');

    final undated = programme.copyWith(clearStartDate: true);
    fit.saveProgramme(undated);
    expect(fit.programmeCurrentWeekIndex(undated, now: DateTime(2026, 11, 1)), 0);
    expect(fit.activeProgrammeForDay(DateTime(2026, 11, 1))?.weekIndex, 0);
  });

  test('completing a planned strength routine marks its slot done and persists', () async {
    final programmeId = importStarter();
    final programme = fit.programmeById(programmeId)!;
    final slot = programme.weeks.first.slotsOn(1).single;
    final routine = fit.routineById(slot.routineId!)!;
    const ref = ProgrammeSlotRef(programmeId: 'gm-starter-4w', weekIndex: 0, weekday: 1, slotIndex: 0);

    expect(fit.isProgrammeSlotDone(programmeId, 0, 1, 0), isFalse);
    fit.startRoutine(routine, programmeSlot: ref);
    expect(fit.session?.routineId, routine.id);
    expect(fit.session?.programmeSlot, ref);
    fit.endCountdown();
    fit.toggleSet(0, 0);
    fit.finishSession();

    expect(fit.isProgrammeSlotDone(programmeId, 0, 1, 0), isTrue);
    final completion = fit.programmeCompletionFor(programmeId, 0, 1, 0)!;
    expect(completion.linkedId, startsWith('strength:'));
    expect(fit.programmeProgress, hasLength(1));

    fit.persistNow();
    fit.loadFromStore();
    expect(fit.isProgrammeSlotDone(programmeId, 0, 1, 0), isTrue);
    expect(fit.programmeCompletionFor(programmeId, 0, 1, 0)!.linkedId, completion.linkedId);

    expect(fit.undoProgrammeSlot(programmeId, 0, 1, 0), isTrue);
    expect(fit.isProgrammeSlotDone(programmeId, 0, 1, 0), isFalse);
    fit.saveAndExit();
  });

  test('a saved run links its slot once and editing the run does not duplicate completion', () async {
    final programmeId = importStarter();
    final programme = fit.programmeById(programmeId)!;
    final slot = programme.weeks.first.slotsOn(2).single;
    final template = fit.intervalTemplateById(slot.runSessionId!)!;
    const ref = ProgrammeSlotRef(programmeId: 'gm-starter-4w', weekIndex: 0, weekday: 2, slotIndex: 0);
    final run = RunSession(
      id: 'run-slot-1',
      start: DateTime(2026, 12, 29, 7),
      end: DateTime(2026, 12, 29, 7, 30),
      sport: RunSport.run,
      type: runTypeForPurpose(template.purpose),
      name: template.name,
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: 5000,
      source: RunSource.gps,
      programmeSlot: ref,
    );

    final decoded = RunSession.fromJson(run.toJson());
    expect(decoded.programmeSlot, ref);
    expect(run.withName('Renamed').programmeSlot, ref);
    expect(run.withType(RunType.threshold).programmeSlot, ref);
    expect(run.withInterval({'id': 'x'}).programmeSlot, ref);

    expect(fit.linkSavedRunToProgrammeSlot(run), isTrue);
    expect(fit.programmeCompletionFor(programmeId, 0, 2, 0)!.linkedId, 'run-slot-1');
    expect(fit.linkSavedRunToProgrammeSlot(run.withName('Edited later')), isFalse);
    expect(fit.programmeProgress, hasLength(1));
    expect(fit.programmeCompletionFor(programmeId, 0, 2, 0)!.linkedId, 'run-slot-1');

    fit.persistNow();
    fit.loadFromStore();
    expect(fit.programmeCompletionFor(programmeId, 0, 2, 0)!.linkedId, 'run-slot-1');
  });

  test('saving a run through the controller calls onSaved with its programme reference', () async {
    final dir = await Directory.systemTemp.createTemp('programme_run_controller');
    final store = RunStore.forTesting(dir);
    await store.init();
    final previous = TrainingLog.instance;
    TrainingLog.instance = TrainingLog(store: store, sessions: () => const [], isCardio: (_) => false);
    try {
      final saved = <RunSession>[];
      final controller = RunController(
        recorder: RunRecorder(location: _NoopLocation()),
        store: store,
        onSaved: saved.add,
        checkpointEvery: const Duration(minutes: 1),
      );
      const ref = ProgrammeSlotRef(programmeId: 'p1', weekIndex: 0, weekday: 2, slotIndex: 0);
      final run = RunSession(
        id: 'run-controller-1',
        start: DateTime(2026, 12, 29, 7),
        end: DateTime(2026, 12, 29, 7, 20),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Easy',
        elapsedSec: 1200,
        movingSec: 1200,
        distanceM: 3000,
        source: RunSource.gps,
        programmeSlot: ref,
      );

      await controller.save(run);
      expect(saved, hasLength(1));
      expect(saved.single.id, 'run-controller-1');
      expect(saved.single.programmeSlot, ref);
      controller.dispose();
    } finally {
      TrainingLog.instance = previous;
      await dir.delete(recursive: true);
    }
  });

  testWidgets('Today card lists both sessions on a double day with purpose, notes and completion state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    addRunTemplate();
    final liftId = addLift('Lift A');
    final today = DateTime(2026, 12, 28, 9);
    final programme = Programme(
      id: 'p-today',
      name: 'Double day block',
      startDate: DateTime(2026, 12, 28),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [
            const ProgrammeSlot.run('t-run', label: 'AM'),
            ProgrammeSlot.routine(liftId, label: 'PM'),
          ],
        }),
      ],
    );
    fit.saveProgramme(programme);
    fit.setActiveProgramme('p-today');

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ProgrammeTodayCard(now: today),
        ),
      ),
    ));
    await settle(tester);

    expect(find.text("TODAY'S PROGRAMME"), findsOneWidget);
    expect(find.text('Double day block'), findsOneWidget);
    expect(find.textContaining('Week 1'), findsOneWidget);
    expect(find.textContaining('Base'), findsOneWidget);
    expect(find.text('Easy + strides'), findsOneWidget);
    expect(find.text('Lift A'), findsOneWidget);
    expect(find.textContaining(t.restEasyRun), findsOneWidget);
    expect(find.textContaining('Relaxed and conversational'), findsOneWidget);
    expect(find.textContaining('· AM'), findsOneWidget);
    expect(find.textContaining('· PM'), findsOneWidget);
    expect(find.byType(ProgrammeSlotCard), findsNWidgets(2));

    final runKey = programmeSlotKey('p-today', 0, 1, 0);
    final liftKey = programmeSlotKey('p-today', 0, 1, 1);
    await tester.tap(find.byKey(ValueKey('programme-done-$runKey')));
    await settle(tester);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 0), isTrue);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 1), isFalse, reason: 'slots complete independently');
    expect(find.byKey(ValueKey('programme-undo-$runKey')), findsOneWidget);
    expect(find.byKey(ValueKey('programme-start-$liftKey')), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('programme-done-$liftKey')));
    await settle(tester);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 1), isTrue);

    await tester.tap(find.byKey(ValueKey('programme-undo-$runKey')));
    await settle(tester);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 0), isFalse);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 1), isTrue);
    await tester.tap(find.byKey(ValueKey('programme-undo-$liftKey')));
    await settle(tester);
    expect(fit.isProgrammeSlotDone('p-today', 0, 1, 1), isFalse);

    // Starting the planned run opens the start sheet prefilled with the
    // session's template, purpose, target and notes.
    await tester.tap(find.byKey(ValueKey('programme-start-$runKey')));
    await settle(tester);
    expect(find.text(t.runStartTitle), findsOneWidget);
    expect(find.textContaining(t.restEasyRun), findsWidgets);
    expect(find.textContaining('Relaxed and conversational'), findsWidgets);
    expect(find.text('Easy + strides'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);

    // Starting the planned routine carries the slot reference into the session.
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: ProgrammeTodayCard(now: today)),
    ));
    await settle(tester);
    await tester.tap(find.byKey(ValueKey('programme-start-$liftKey')));
    await settle(tester);
    expect(fit.session?.routineId, liftId);
    expect(fit.session?.programmeSlot,
        const ProgrammeSlotRef(programmeId: 'p-today', weekIndex: 0, weekday: 1, slotIndex: 1));
    fit.saveAndExit();
  });

  testWidgets('the run start sheet prefilled from a programme carries the slot on start', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final template = IntervalTemplate(
      id: 't-tempo',
      name: 'Tempo 20',
      purpose: RunSessionPurpose.threshold,
      notes: 'Stay controlled',
      blocks: const [
        IntervalBlock(steps: [
          IntervalStep(kind: IntervalKind.work, seconds: 1200, target: StepTarget(racePace: RacePace.threshold)),
        ]),
      ],
    );
    fit.saveIntervalTemplate(template);
    const ref = ProgrammeSlotRef(programmeId: 'p1', weekIndex: 1, weekday: 4, slotIndex: 0);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showRunStartSheet(context, template: template, programmeSlot: ref),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await settle(tester);

    expect(find.text('Tempo 20'), findsOneWidget);
    expect(find.textContaining('Threshold'), findsWidgets);
    expect(find.text('Stay controlled'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await settle(tester, 2);
    expect(RunSetup.interval?.id, 't-tempo');
    expect(RunSetup.sport, RunSport.run);
    expect(RunSetup.type, RunType.threshold);
    expect(RunSetup.programmeSlot, ref);

    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
  });

  testWidgets('programmes summary opens the schedule and switches saved active plans', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    addRunTemplate();
    final liftId = addLift('Base Lift');
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final programme = Programme(
      id: 'p-screen',
      name: 'Screen Programme',
      source: 'Fixture source',
      startDate: start,
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [
            const ProgrammeSlot.run('t-run'),
            ProgrammeSlot.routine(liftId),
          ],
        }),
        const ProgrammeWeek(phase: 'Build', days: {
          1: [ProgrammeSlot.routine('Missing Lift')],
          2: [ProgrammeSlot.run('t-run')],
        }),
      ],
    );
    fit.saveProgramme(programme);
    final other = Programme(
      id: 'p-other',
      name: 'Other Programme',
      weeks: [
        ProgrammeWeek(phase: 'Build', days: {
          start.weekday: [ProgrammeSlot.routine(liftId)],
        }),
      ],
    );
    fit.saveProgramme(other);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);

    // No active plan: the two saved plans are listed under Start a plan.
    expect(fit.activeProgrammeId, isEmpty);
    expect(find.byKey(const ValueKey('programme-start-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-saved-p-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-saved-p-other')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('programme-saved-p-screen')));
    await settle(tester);
    expect(fit.activeProgrammeId, 'p-screen');
    expect(find.byKey(const ValueKey('programme-active-card')), findsOneWidget);
    expect(find.text('Screen Programme'), findsOneWidget);
    expect(find.textContaining(t.programmeWeekOf(1, 2)), findsOneWidget);
    expect(find.textContaining('Base'), findsWidgets);
    expect(find.byKey(const ValueKey('programme-view-schedule')), findsOneWidget);

    // Opening the schedule shows week phases, sessions and missing references.
    await tester.tap(find.byKey(const ValueKey('programme-view-schedule')));
    await settle(tester);
    expect(fit.route, 'programme-edit');
    expect(fit.editingProgrammeId, 'p-screen');
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);
    expect(find.text(t.programmeScheduleTitle), findsOneWidget);
    expect(find.text(t.programmeWeekOf(1, 2)), findsOneWidget);
    expect(find.text('Easy + strides'), findsOneWidget);
    expect(find.text('Base Lift'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editor-week-next')));
    await settle(tester);
    expect(find.text(t.programmeWeekOf(2, 2)), findsOneWidget);
    expect(find.text('Missing Lift'), findsWidgets);
    expect(find.textContaining(t.programmeMissing), findsWidgets);

    // Back on the summary, switching goes through the overflow menu and saved plans.
    fit.closeProgrammeEditor();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('programme-overflow')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('programme-menu-switch')));
    await settle(tester);
    expect(find.text(t.programmeSwitchHint), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('programme-saved-p-other')));
    await settle(tester);
    expect(fit.activeProgrammeId, 'p-other');
    expect(find.text('Other Programme'), findsOneWidget);
    expect(find.text(t.actActive.toUpperCase()), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Home shows the active programme sessions for today alongside ad hoc actions', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    importStarter();

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: HomeScreen()),
    ));
    await settle(tester);

    expect(find.byType(ProgrammeTodayCard), findsOneWidget);
    expect(find.text("TODAY'S PROGRAMME"), findsOneWidget);
    expect(find.textContaining('Starter Running + Strength'), findsWidgets);
    // The existing ad-hoc hero remains available below the programme card.
    expect(find.byType(PrimaryButton), findsWidgets);
  });

  test('routine weekday toggles edit My weekly plan even while another programme drives Today', () {
    importStarter();
    final planLift = addLift('Weekly Plan Lift');
    fit.togglePlanDay(DateTime.now().weekday, planLift);

    expect(fit.activeProgramme?.id, isNot(myWeeklyPlanProgrammeId));
    expect(fit.myWeeklyPlan, isNotNull);
    expect(fit.myWeeklyPlanRoutinesOn(DateTime.now()).map((r) => r.id), contains(planLift));
    expect(fit.routinesOn(DateTime.now()), isEmpty,
        reason: 'the active dated/imported programme owns the Today routine schedule');
  });
}

