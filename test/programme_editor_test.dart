import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/intervals/interval_import.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/runs/programmes/programme_import.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/screens/programme_editor_screen.dart';
import 'package:gymmane/screens/programme_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
    fit.editingProgrammeId = null;
  });

  String addRoutine(String name, List<String> exerciseNames) {
    final id = fit.createRoutine(name);
    for (final exerciseName in exerciseNames) {
      final exercise = fit.matchExerciseByName(exerciseName);
      if (exercise != null) fit.toggleRoutineExercise(id, exercise.id);
    }
    return id;
  }

  void addTemplate(String id, String name) {
    fit.saveIntervalTemplate(IntervalTemplate(
      id: id,
      name: name,
      purpose: RunSessionPurpose.easy,
      blocks: const [
        IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 1200)]),
      ],
    ));
  }

  test('exportSingleProgrammeJson exports only the programme and its library references and round-trips', () {
    final routineId = addRoutine('Plan Lift', ['Bench Press']);
    addRoutine('Unrelated Lift', ['Barbell Squat']);
    addTemplate('plan-run', 'Plan Easy');
    addTemplate('other-run', 'Other Easy');
    final bench = fit.matchExerciseByName('Bench Press')!.id;
    fit.saveProgramme(Programme(
      id: 'p-export',
      name: 'Export me',
      notes: 'Carry over',
      familyId: 'gym-fullbody',
      goal: 'strength:generalBase',
      level: 'intermediate',
      startDate: DateTime(2027, 1, 4),
      weeks: [
        ProgrammeWeek(phase: 'Base', targetKm: 12.5, days: {
          1: [
            ProgrammeSlot.routine(
              routineId,
              label: 'AM',
              plannedOverrides: {
                bench: const [PlannedSet(reps: 5, weightKg: 70)],
              },
              manualTargets: {bench},
            ),
          ],
          2: [const ProgrammeSlot.run('plan-run')],
        }),
      ],
    ));

    final json = fit.exportSingleProgrammeJson(fit.programmeById('p-export')!);
    final routines = parsePlan(json);
    final templates = parseIntervalTemplates(json);
    final programmes = parseProgrammes(json);
    expect(routines.map((r) => r.name), ['Plan Lift']);
    expect(routines.any((r) => r.name == 'Unrelated Lift'), isFalse);
    expect(templates.map((t) => t.id), ['plan-run']);
    expect(programmes, hasLength(1));
    expect(programmes.single.name, 'Export me');
    expect(programmes.single.familyId, 'gym-fullbody');
    expect(programmes.single.weeks.single.targetKm, 12.5);
    final routineSlot = programmes.single.weeks.single.slotsOn(1).single;
    expect(routineSlot.plannedOverrides[bench]!.single.weightKg, 70);
    expect(routineSlot.manualTargets, {bench});

    // Apply the exported pack on an empty store.
    fit.resetAllData();
    fit.applyPlan(parsePlan(json));
    for (final template in parseIntervalTemplates(json)) {
      fit.saveIntervalTemplate(template);
    }
    fit.applyProgrammes(parseProgrammes(json));
    final restored = fit.programmes.single;
    expect(restored.name, 'Export me');
    expect(restored.weeks.single.targetKm, 12.5);
    final slot = restored.weeks.single.slotsOn(1).single;
    expect(fit.routineById(slot.routineId!)!.name, 'Plan Lift');
    expect(slot.plannedOverrides[bench]!.single.weightKg, 70);
    expect(fit.intervalTemplateById(restored.weeks.single.slotsOn(2).single.runSessionId!)!.name, 'Plan Easy');
  });

  testWidgets('blank programme creation and full structural editing persist', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final routineId = addRoutine('Plan Lift', ['Bench Press']);
    addTemplate('plan-run', 'Plan Easy');

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeScreen()),
    ));
    await settle(tester);
    await tapVisible(tester, find.byKey(const ValueKey('programme-overflow')));
    await tapVisible(tester, find.byKey(const ValueKey('programme-menu-new')));
    expect(fit.route, 'programme-edit');
    expect(fit.editingProgrammeId, isNotNull);
    final id = fit.editingProgrammeId!;
    expect(fit.programmeById(id), isNotNull);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);
    expect(find.text(t.programmeScheduleTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-plan-settings')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-name')), findsNothing);
    expect(find.byKey(const ValueKey('editor-share')), findsNothing);
    expect(find.text(t.programmeNoSessionsWeek), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-add-session')), findsOneWidget);
    // No per-day plus buttons are rendered.
    expect(find.byKey(const ValueKey('editor-add-slot-0-1')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('editor-plan-settings')));
    expect(find.byKey(const ValueKey('editor-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-share')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('editor-name')), 'Autumn Base');
    await tester.enterText(find.byKey(const ValueKey('editor-notes')), 'Build steadily');
    await settle(tester, 3);
    expect(fit.programmeById(id)!.name, 'Autumn Base');
    expect(fit.programmeById(id)!.notes, 'Build steadily');

    await tester.enterText(find.byKey(const ValueKey('editor-phase-0')), 'Accumulation');
    await settle(tester, 3);
    expect(fit.programmeById(id)!.weeks.first.phase, 'Accumulation');

    // One selected week at a time: adding a week selects it and hides week 0.
    await tapVisible(tester, find.byKey(const ValueKey('editor-week-add')));
    expect(fit.programmeById(id)!.weeks, hasLength(2));
    expect(find.byKey(const ValueKey('editor-week-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-week-0')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('editor-phase-1')), 'Intensification');
    await settle(tester, 3);
    expect(fit.programmeById(id)!.weeks[1].phase, 'Intensification');

    // Prev/next navigation renders only the selected week.
    await tapVisible(tester, find.byKey(const ValueKey('editor-week-prev')));
    expect(find.byKey(const ValueKey('editor-week-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-week-1')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('editor-week-next')));
    expect(find.byKey(const ValueKey('editor-week-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-week-0')), findsNothing);

    // Duplicate selects the copy; deleting it clamps selection back to week 1.
    await tapVisible(tester, find.byKey(const ValueKey('editor-week-duplicate-1')));
    expect(fit.programmeById(id)!.weeks, hasLength(3));
    final copiedPhase = tester.widget<TextField>(find.byKey(const ValueKey('editor-phase-2')));
    expect(copiedPhase.controller!.text, 'Intensification');
    expect(find.byKey(const ValueKey('editor-week-2')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('editor-week-delete-2')));
    expect(fit.programmeById(id)!.weeks, hasLength(2));
    expect(fit.programmeById(id)!.weeks[1].phase, 'Intensification');
    expect(find.byKey(const ValueKey('editor-week-1')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('editor-week-prev')));
    // Add a routine slot and a run slot to Monday via the Add session sheet.
    await tapVisible(tester, find.byKey(const ValueKey('editor-add-session')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-add-day-1')));
    await tapVisible(tester, find.byKey(ValueKey('editor-pick-routine-$routineId')));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1), hasLength(1));
    // Only Monday has sessions, so other weekdays are not rendered.
    expect(find.text(t.weekday(2).toUpperCase()), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('editor-add-session')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-add-day-1')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-pick-run-plan-run')));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1), hasLength(2));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1).last.isRun, isTrue);
    // Slot rows are tap-to-edit with no inline edit/delete buttons.
    expect(find.byKey(const ValueKey('editor-slot-edit-0-1-0')), findsNothing);
    expect(find.byKey(const ValueKey('editor-slot-remove-0-1-0')), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('editor-slot-0-1-0'))).height, greaterThanOrEqualTo(44));

    // Reorder via the slot sheet: move run above routine then back.
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-0-1-1')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-up-0-1-1')));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1).first.isRun, isTrue);
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-0-1-0')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-down-0-1-0')));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1).first.isStrength, isTrue);

    // Tap the slot row to edit its label.
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-0-1-0')));
    await tester.enterText(find.byKey(const ValueKey('editor-slot-label')), 'AM');
    await settle(tester, 3);
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1).first.label, 'AM');

    // Edit a target and verify the manual marker.
    final bench = fit.matchExerciseByName('Bench Press')!.id;
    await tapVisible(tester, find.byKey(ValueKey('editor-target-$bench')));
    await tester.enterText(find.byKey(const ValueKey('target-sets')), '4');
    await tester.enterText(find.byKey(const ValueKey('target-reps')), '5');
    await tester.enterText(find.byKey(const ValueKey('target-weight')), '70');
    await tapVisible(tester, find.byKey(const ValueKey('target-save')));
    await settle(tester, 4);
    expect(find.textContaining(t.programmeManualTarget), findsWidgets);
    final editedSlot = fit.programmeById(id)!.weeks[0].slotsOn(1).first;
    expect(editedSlot.manualTargets, contains(bench));
    expect(editedSlot.plannedOverrides[bench], hasLength(4));
    expect(editedSlot.plannedOverrides[bench]!.first.reps, 5);
    expect(editedSlot.plannedOverrides[bench]!.first.weightKg, 70);

    // Reset the target to the routine target.
    await tapVisible(tester, find.byKey(ValueKey('editor-target-$bench')));
    await tapVisible(tester, find.byKey(const ValueKey('target-reset')));
    await settle(tester, 4);
    final resetSlot = fit.programmeById(id)!.weeks[0].slotsOn(1).first;
    expect(resetSlot.manualTargets, isEmpty);
    expect(resetSlot.plannedOverrides, isEmpty);

    // Close the slot sheet and remove the run slot via its sheet.
    await tester.tapAt(const Offset(10, 10));
    await settle(tester, 6);
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-0-1-1')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-remove-0-1-1')));
    expect(fit.programmeById(id)!.weeks[0].slotsOn(1), hasLength(1));

    // Activate, edit start date via picker cancel, persist and reload.
    await tapVisible(tester, find.byKey(const ValueKey('editor-activate')));
    expect(fit.activeProgrammeId, id);
    await tapVisible(tester, find.byKey(const ValueKey('editor-start-date')));
    await settle(tester, 4);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester, 8);

    fit.persistNow();
    fit.loadFromStore();
    final loaded = fit.programmeById(id)!;
    expect(loaded.name, 'Autumn Base');
    expect(loaded.notes, 'Build steadily');
    expect(loaded.weeks, hasLength(2));
    expect(loaded.weeks[0].phase, 'Accumulation');
    expect(loaded.weeks[1].phase, 'Intensification');
    expect(loaded.weeks[0].slotsOn(1).single.label, 'AM');
    expect(loaded.weeks[0].slotsOn(1).single.routineId, routineId);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('target editor preserves warm-ups, labels working sets and warns on varied sets', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final routineId = addRoutine('Warmup Lift', ['Bench Press']);
    final bench = fit.matchExerciseByName('Bench Press')!.id;
    fit.setPlannedSets(routineId, bench, const [
      PlannedSet(reps: 10, weightKg: 40, kind: SetKind.warmup),
      PlannedSet(reps: 8, weightKg: 60),
      PlannedSet(reps: 6, weightKg: 65),
    ]);
    final programme = fit.createBlankProgramme(name: 'Warmup plan');
    fit.addProgrammeSlot(programme.id, 0, 1, ProgrammeSlot.routine(routineId));
    fit.openProgrammeEditor(programme.id);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);

    await tapVisible(tester, find.byKey(const ValueKey('editor-slot-0-1-0')));
    await tapVisible(tester, find.byKey(ValueKey('editor-target-$bench')));
    expect(find.byKey(const ValueKey('target-warmup-count')), findsOneWidget);
    expect(find.text(t.programmeWarmupCount(1)), findsOneWidget);
    expect(find.text(t.programmeWarmupsKept), findsOneWidget);
    expect(find.text(t.programmeWorkingVaried), findsOneWidget);
    final setsField = tester.widget<TextField>(find.byKey(const ValueKey('target-sets')));
    expect(setsField.controller!.text, '2');
    expect(find.text(t.programmeWorkingSets), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('target-sets')), '3');
    await tester.enterText(find.byKey(const ValueKey('target-reps')), '5');
    await tester.enterText(find.byKey(const ValueKey('target-weight')), '70');
    await tapVisible(tester, find.byKey(const ValueKey('target-save')));
    await settle(tester, 4);
    final slot = fit.programmeById(programme.id)!.weeks[0].slotsOn(1).single;
    final planned = slot.plannedOverrides[bench]!;
    expect(slot.manualTargets, contains(bench));
    expect(planned, hasLength(4));
    expect(planned.first.kind, SetKind.warmup);
    expect(planned.first.reps, 10);
    expect(planned.first.weightKg, 40);
    expect(planned.skip(1).every((set) => set.reps == 5 && set.weightKg == 70), isTrue);

    // After saving uniform working sets, reopening no longer warns about variation.
    await tapVisible(tester, find.byKey(ValueKey('editor-target-$bench')));
    expect(find.byKey(const ValueKey('target-warmup-count')), findsOneWidget);
    expect(find.text(t.programmeWorkingVaried), findsNothing);
    final reopenedSets = tester.widget<TextField>(find.byKey(const ValueKey('target-sets')));
    expect(reopenedSets.controller!.text, '3');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('generated and missing-reference programmes open in the editor readably', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final generated = fit.generateAndSaveProgramme(
      const ProgrammeSetup(
        goalType: ProgrammeGoalType.strength,
        level: ProgrammeLevel.beginner,
        availableWeekdays: {1, 3, 5},
        equipment: EquipmentTier.home,
        startDate: null,
      ),
      now: DateTime(2026, 12, 28),
    );
    fit.openProgrammeEditor(generated.programme.id);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);
    expect(find.text(t.programmeScheduleTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-plan-settings')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-name')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('editor-plan-settings')));
    expect(find.byKey(const ValueKey('editor-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-week-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-slot-0-1-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('editor-share')), findsOneWidget);

    // A programme with a missing routine and run reference renders warnings.
    fit.saveProgramme(const Programme(
      id: 'p-missing-edit',
      name: 'Missing refs',
      startDate: null,
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          2: [
            ProgrammeSlot.routine('gone-routine', label: 'PM'),
            ProgrammeSlot.run('gone-run'),
          ],
        }),
      ],
    ));
    fit.openProgrammeEditor('p-missing-edit');
    await settle(tester, 4);
    expect(find.textContaining(t.programmeMissing), findsWidgets);
    expect(find.textContaining('gone-routine'), findsWidgets);
    expect(find.textContaining('gone-run'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('editing a generated programme supports deleting a week and switching the run session', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    addTemplate('a-run', 'A run');
    addTemplate('b-run', 'B run');
    final generated = fit.generateAndSaveProgramme(
      ProgrammeSetup(
        goalType: ProgrammeGoalType.running,
        runGoal: RunDistanceGoal.generalBase,
        level: ProgrammeLevel.beginner,
        availableWeekdays: const {1, 3, 5},
        equipment: EquipmentTier.fullGym,
        startDate: DateTime(2026, 12, 28),
      ),
      now: DateTime(2026, 12, 28),
    );
    final id = generated.programme.id;
    fit.openProgrammeEditor(id);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);
    final weeksBefore = fit.programmeById(id)!.weeks.length;
    expect(weeksBefore, greaterThan(1));

    fit.deleteProgrammeWeek(id, weeksBefore - 1);
    await settle(tester, 3);
    expect(fit.programmeById(id)!.weeks, hasLength(weeksBefore - 1));

    // Pick a run slot, open its edit sheet and switch to the other template.
    final firstWeek = fit.programmeById(id)!.weeks.first;
    int? day;
    for (final entry in firstWeek.days.entries) {
      if (entry.value.isNotEmpty && entry.value.first.isRun) {
        day = entry.key;
        break;
      }
    }
    expect(day, isNotNull);
    await tapVisible(tester, find.byKey(ValueKey('editor-slot-0-$day-0')));
    expect(find.byKey(const ValueKey('editor-pick-run-b-run')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('editor-change-session')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-pick-run-b-run')));
    expect(fit.programmeById(id)!.weeks.first.slotsOn(day!).first.runSessionId, 'b-run');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('deleting a programme asks for confirmation and returns to programmes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final programme = fit.createBlankProgramme(name: 'Delete me');
    fit.openProgrammeEditor(programme.id);
    fit.resetRoute('programme-edit');
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: ProgrammeEditorScreen()),
    ));
    await settle(tester);
    expect(find.byKey(const ValueKey('editor-delete')), findsNothing);
    await tapVisible(tester, find.byKey(const ValueKey('editor-plan-settings')));
    await tapVisible(tester, find.byKey(const ValueKey('editor-delete')));
    await settle(tester, 4);
    expect(find.text(t.programmeDeleteProgrammeTitle), findsOneWidget);
    await tester.tap(find.text(t.delete).last);
    await settle(tester, 6);
    expect(fit.programmeById(programme.id), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
