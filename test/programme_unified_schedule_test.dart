import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/intervals/interval_import.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/programmes/programme_import.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/screens/routine_edit_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
  });

  String routine(String name) {
    final id = fit.createRoutine(name);
    fit.toggleRoutineExercise(id, fit.allExercises.first.id);
    return id;
  }

  Programme sample({
    String id = 'p-meta',
    String name = 'Meta Programme',
    bool withOverrides = true,
  }) =>
      Programme(
        id: id,
        name: name,
        notes: 'Generated test plan',
        source: 'Unit source',
        licence: 'Original structure',
        familyId: '3q2l',
        goal: 'marathon',
        level: 'intermediate',
        setup: const {'days': 5, 'eventDate': '2027-04-25'},
        generatedAt: DateTime.utc(2026, 12, 27, 10, 30),
        startDate: DateTime(2026, 12, 28),
        weeks: [
          ProgrammeWeek(phase: 'Base', days: {
            1: [
              ProgrammeSlot.routine(
                'r1',
                label: 'AM',
                plannedOverrides: withOverrides
                    ? const {
                        'bench': [PlannedSet(reps: 5, weightKg: 70)],
                      }
                    : const {},
                manualTargets: withOverrides ? const {'bench'} : const {},
              ),
            ],
            3: [const ProgrammeSlot.run('t-tempo', label: 'PM')],
          }),
          const ProgrammeWeek(phase: 'Build', days: {
            7: [ProgrammeSlot.run('t-long')],
          }),
        ],
      );

  test('a legacy backup with weeklyPlan and planExtras migrates once into My weekly plan', () async {
    final a = routine('A');
    final b = routine('B');
    final c = routine('C');
    fit.saveProgramme(sample(id: 'legacy-other', name: 'Other'));
    fit.setActiveProgramme('legacy-other');
    fit.weeklyPlan[1] = a;
    fit.weeklyPlan[3] = b;
    fit.planExtras[3] = [c];
    fit.multiPlan = true;
    final legacy = Map<String, dynamic>.from(fit.toJson());
    legacy.remove('programmes');
    legacy.remove('activeProgramme');
    legacy.remove('programmeSchema');
    legacy.remove('weeklyPlanMigrated');
    legacy.remove('programmeProgress');
    legacy.remove('programmeAdaptive');

    await fit.resetAllData();
    expect(fit.programmes, isEmpty);
    fit.applyBackup(legacy);

    final myPlan = fit.myWeeklyPlan!;
    expect(myPlan.id, myWeeklyPlanProgrammeId);
    expect(myPlan.name, 'My weekly plan');
    expect(myPlan.startDate, isNull);
    expect(myPlan.weeks, hasLength(1));
    expect(myPlan.weeks.single.slotsOn(1).map((s) => s.routineId), [a]);
    expect(myPlan.weeks.single.slotsOn(3).map((s) => s.routineId), [b, c]);
    expect(fit.weeklyPlan, {1: a, 3: b});
    expect(fit.planExtras, {3: [c]});
    expect(fit.activeProgrammeId, myWeeklyPlanProgrammeId,
        reason: 'migration keeps the old weekday plan on Today when nothing else was active');
    expect(fit.routinesOn(DateTime(2026, 12, 28)).map((r) => r.id), [a],
        reason: 'migrated weekday schedule still drives Today');

    fit.persistNow();
    fit.loadFromStore();
    expect(fit.programmes.where((p) => p.id == myWeeklyPlanProgrammeId), hasLength(1));
    expect(fit.myWeeklyPlan!.weeks.single.slotsOn(3), hasLength(2));
    expect(fit.toJson()['programmeSchema'], 2);
    expect(fit.toJson()['weeklyPlanMigrated'], isTrue);
  });

  test('a migrated weekly plan keeps the existing active programme when one was set', () {
    final a = routine('A');
    fit.saveProgramme(sample(id: 'p-active', name: 'Active plan'));
    fit.setActiveProgramme('p-active');
    final backup = Map<String, dynamic>.from(fit.toJson());
    backup['weeklyPlan'] = {'1': a};
    backup.remove('weeklyPlanMigrated');
    backup.remove('programmeSchema');

    fit.applyBackup(backup);
    expect(fit.activeProgrammeId, 'p-active');
    expect(fit.myWeeklyPlan, isNotNull);
    expect(fit.myWeeklyPlan!.weeks.single.slotsOn(1).single.routineId, a);
  });

  test('routine weekday toggles edit My weekly plan independently of the active programme', () {
    final a = routine('A');
    final b = routine('B');
    fit.saveProgramme(sample(id: 'p-other', name: 'Other'));
    fit.setActiveProgramme('p-other');

    fit.toggleMultiPlan();
    fit.togglePlanDay(1, a);
    fit.togglePlanDay(1, b);
    expect(fit.activeProgrammeId, 'p-other');
    expect(fit.myWeeklyPlan!.weeks.single.slotsOn(1).map((s) => s.routineId), [a, b]);
    expect(fit.weeklyPlan, {1: a});
    expect(fit.planExtras, {1: [b]});
    expect(fit.routinesOn(DateTime(2026, 12, 28)), isEmpty,
        reason: 'the active dated plan owns Today routines');

    fit.togglePlanDay(1, a);
    expect(fit.myWeeklyPlan!.weeks.single.slotsOn(1).map((s) => s.routineId), [b]);
    fit.setActiveProgramme(myWeeklyPlanProgrammeId);
    expect(fit.routinesOn(DateTime(2026, 12, 28)).single.id, b);
  });

  test('only one programme is active and switching is persisted', () async {
    fit.saveProgramme(sample(id: 'p-a', name: 'A'));
    fit.saveProgramme(sample(id: 'p-b', name: 'B'));
    fit.setActiveProgramme('p-a');
    expect(fit.activeProgramme?.id, 'p-a');
    fit.setActiveProgramme('p-b');
    expect(fit.activeProgramme?.id, 'p-b');
    fit.setActiveProgramme('p-a');
    fit.persistNow();
    fit.loadFromStore();
    expect(fit.activeProgramme?.id, 'p-a');
  });

  test('metadata, slot target overrides and manual markers round-trip through persistence and backup', () async {
    fit.saveProgramme(sample());
    fit.persistNow();
    fit.loadFromStore();

    var loaded = fit.programmeById('p-meta')!;
    expect(loaded.familyId, '3q2l');
    expect(loaded.goal, 'marathon');
    expect(loaded.level, 'intermediate');
    expect(loaded.setup, {'days': 5, 'eventDate': '2027-04-25'});
    expect(loaded.generatedAt, DateTime.utc(2026, 12, 27, 10, 30));
    final slot = loaded.weeks.first.slotsOn(1).single;
    expect(slot.label, 'AM');
    expect(slot.plannedOverrides['bench']!.single.reps, 5);
    expect(slot.plannedOverrides['bench']!.single.weightKg, 70);
    expect(slot.manualTargets, {'bench'});

    final backup = fit.toJson();
    await fit.resetAllData();
    fit.applyBackup(backup);
    loaded = fit.programmeById('p-meta')!;
    expect(loaded.familyId, '3q2l');
    expect(loaded.weeks.first.slotsOn(1).single.plannedOverrides['bench']!.single.weightKg, 70);
    expect(loaded.weeks.first.slotsOn(1).single.manualTargets, {'bench'});
  });

  test('old programme JSON without new fields still loads with defaults', () {
    final legacy = Programme.fromJson({
      'v': 1,
      'id': 'old',
      'name': 'Old plan',
      'weeks': [
        {
          'phase': 'Base',
          'days': {
            '1': [
              {'routineId': 'r1', 'label': 'AM'},
            ],
          },
        },
      ],
    });
    expect(legacy.familyId, isEmpty);
    expect(legacy.goal, isEmpty);
    expect(legacy.level, isEmpty);
    expect(legacy.setup, isEmpty);
    expect(legacy.generatedAt, isNull);
    expect(legacy.weeks.single.slotsOn(1).single.plannedOverrides, isEmpty);
    expect(legacy.weeks.single.slotsOn(1).single.manualTargets, isEmpty);
  });

  test('programme pack export/import keeps metadata, slot overrides and manual markers', () {
    final r = routine('Imported routine');
    fit.saveIntervalTemplate(const IntervalTemplate(
      id: 't-run',
      name: 'Easy run',
      purpose: RunSessionPurpose.easy,
      blocks: [
        IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 1800)]),
      ],
    ));
    fit.saveProgramme(Programme(
      id: 'p-pack',
      name: 'Pack plan',
      familyId: '80-20',
      goal: 'half',
      level: 'advanced',
      setup: const {'days': 4},
      generatedAt: DateTime.utc(2027, 1, 2),
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [
            ProgrammeSlot.routine(
              r,
              plannedOverrides: const {
                'bench': [PlannedSet(reps: 4, weightKg: 80)],
              },
              manualTargets: const {'bench'},
            ),
          ],
          2: [const ProgrammeSlot.run('t-run')],
        }),
      ],
    ));

    final json = fit.exportProgrammePack();
    final parsed = parseProgrammes(json);
    expect(parsed, hasLength(1));
    expect(parsed.single.familyId, '80-20');
    expect(parsed.single.goal, 'half');
    expect(parsed.single.setup, {'days': 4});
    final slot = parsed.single.weeks.single.slotsOn(1).single;
    expect(slot.plannedOverrides['bench']!.single.weightKg, 80);
    expect(slot.manualTargets, {'bench'});
    expect(parseIntervalTemplates(json), hasLength(1));

    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect((decoded['programmes'] as List).single['familyId'], '80-20');
  });

  test('editor APIs manage weeks, phases, slots, targets and persist', () async {
    fit.saveProgramme(const Programme(
      id: 'p-edit',
      name: 'Editable',
      weeks: [
        ProgrammeWeek(phase: 'Base', days: {
          1: [ProgrammeSlot.routine('r1', label: 'AM')],
        }),
      ],
    ));
    final r2 = routine('Second');
    final r3 = routine('Third');
    fit.saveIntervalTemplate(const IntervalTemplate(
      id: 't-edit',
      name: 'Tempo',
      blocks: [
        IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 600)]),
      ],
    ));

    expect(fit.addProgrammeWeek('p-edit', phase: 'Build'), isTrue);
    expect(fit.programmeById('p-edit')!.weeks, hasLength(2));
    expect(fit.setProgrammeWeekPhase('p-edit', 1, 'Peak'), isTrue);
    expect(fit.addProgrammeSlot('p-edit', 0, 1, ProgrammeSlot.routine(r2)), isTrue);
    expect(fit.addProgrammeSlot('p-edit', 0, 1, const ProgrammeSlot.run('t-edit')), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[0].slotsOn(1), hasLength(3));

    expect(fit.moveProgrammeSlot('p-edit', 0, 1, 2, 0), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[0].slotsOn(1).first.isRun, isTrue);
    expect(fit.setProgrammeSlotLabel('p-edit', 0, 1, 0, 'PM'), isTrue);
    expect(fit.assignProgrammeSlotRoutine('p-edit', 0, 1, 0, r3), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[0].slotsOn(1).first.routineId, r3);
    expect(fit.assignProgrammeSlotRunSession('p-edit', 0, 1, 0, 't-edit'), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[0].slotsOn(1).first.runSessionId, 't-edit');

    expect(fit.setProgrammeSlotPlanned('p-edit', 1, 2, 0, 'bench', const [PlannedSet(reps: 6, weightKg: 60)], manual: false),
        isFalse,
        reason: 'slot does not exist yet');
    expect(fit.addProgrammeSlot('p-edit', 1, 2, ProgrammeSlot.routine(r2)), isTrue);
    expect(fit.setProgrammeSlotPlanned('p-edit', 1, 2, 0, 'bench', const [PlannedSet(reps: 6, weightKg: 60)], manual: false),
        isTrue);
    expect(fit.programmeById('p-edit')!.weeks[1].slotsOn(2).single.manualTargets, isEmpty);
    expect(fit.setProgrammeSlotPlanned('p-edit', 1, 2, 0, 'bench', const [PlannedSet(reps: 5, weightKg: 65)]),
        isTrue);
    expect(fit.programmeById('p-edit')!.weeks[1].slotsOn(2).single.manualTargets, {'bench'});
    expect(fit.clearProgrammeSlotManualTarget('p-edit', 1, 2, 0, 'bench'), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[1].slotsOn(2).single.manualTargets, isEmpty);
    expect(fit.programmeById('p-edit')!.weeks[1].slotsOn(2).single.plannedOverrides['bench']!.single.reps, 5);
    expect(fit.clearProgrammeSlotTargets('p-edit', 1, 2, 0), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[1].slotsOn(2).single.hasOverrides, isFalse);

    expect(fit.duplicateProgrammeWeek('p-edit', 0), isTrue);
    expect(fit.programmeById('p-edit')!.weeks, hasLength(3));
    expect(fit.moveProgrammeWeek('p-edit', 2, 1), isTrue);
    expect(fit.programmeById('p-edit')!.weeks[1].phase, 'Peak');
    expect(fit.deleteProgrammeWeek('p-edit', 2), isTrue);
    expect(fit.removeProgrammeSlot('p-edit', 0, 1, 0), isTrue);
    expect(fit.renameProgramme('p-edit', 'Renamed'), isTrue);
    expect(fit.setProgrammeNotes('p-edit', 'Edited notes'), isTrue);
    fit.setProgrammeStartDate('p-edit', DateTime(2027, 2, 1));
    expect(fit.programmeById('p-edit')!.startDate, DateTime(2027, 2, 1));

    // Built-in repeating plan stays one undated week.
    expect(fit.addProgrammeWeek(myWeeklyPlanProgrammeId), isFalse);
    fit.saveProgramme(const Programme(
      id: myWeeklyPlanProgrammeId,
      name: 'My weekly plan',
      weeks: [
        ProgrammeWeek(days: {
          1: [ProgrammeSlot.routine('r1'), ProgrammeSlot.routine('r2')],
        }),
      ],
    ));
    expect(fit.myWeeklyPlan!.weeks, hasLength(1));
    expect(fit.weeklyPlan[1], 'r1');
    expect(fit.planExtras[1], ['r2']);

    fit.persistNow();
    fit.loadFromStore();
    final loaded = fit.programmeById('p-edit')!;
    expect(loaded.name, 'Renamed');
    expect(loaded.notes, 'Edited notes');
    expect(loaded.weeks[1].phase, 'Peak');
    expect(loaded.startDate, DateTime(2027, 2, 1));
    expect(fit.myWeeklyPlan!.weeks.single.slotsOn(1), hasLength(2));
  });

  test('deleting the built-in weekly plan clears the legacy weekday storage', () {
    final r = routine('A');
    fit.togglePlanDay(1, r);
    expect(fit.myWeeklyPlan, isNotNull);
    fit.deleteProgramme(myWeeklyPlanProgrammeId);
    expect(fit.myWeeklyPlan, isNull);
    expect(fit.weeklyPlan, isEmpty);
    expect(fit.activeProgrammeId, isEmpty);
  });

  testWidgets('routine editor shows a hint when a different active programme owns Today', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final r = routine('Lift A');
    fit.togglePlanDay(1, r);
    fit.saveProgramme(sample(id: 'p-active', name: 'Active plan'));
    fit.setActiveProgramme('p-active');
    fit.openRoutine(r);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: AnimatedBuilder(
          animation: fit,
          builder: (context, _) => RoutineEditScreen(key: ValueKey(fit.activeProgrammeId)),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text(t.myWeeklyPlanHint), findsOneWidget);

    fit.setActiveProgramme(myWeeklyPlanProgrammeId);
    await tester.pump();
    expect(find.text(t.myWeeklyPlanHint), findsNothing);
    fit.closeRoutineEdit();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
  });
}
