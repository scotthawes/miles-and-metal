import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/catalog/program_templates.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/programmes/programme_generator.dart';
import 'package:gymmane/runs/programmes/programme_warnings.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => setAppLanguage('en'));
  tearDown(() => setAppLanguage('en'));

  final fixedNow = DateTime(2026, 12, 28, 9);
  final start = DateTime(2026, 12, 28);

  ProgrammeGenerationResult generate(ProgrammeSetup setup, {DateTime? now}) => ProgrammeGenerator.generate(
        setup: setup,
        catalog: kExercises,
        modeOf: (id) => kExerciseModes[id] ?? '',
        now: now ?? fixedNow,
      );

  ProgrammeSetup gymSetup(String familyId, {ProgrammeLevel level = ProgrammeLevel.intermediate}) => ProgrammeSetup(
        goalType: ProgrammeGoalType.strength,
        level: level,
        availableWeekdays: const {1, 2, 3, 4, 5, 6, 7},
        maxSessionMinutes: 90,
        equipment: EquipmentTier.fullGym,
        startDate: start,
        familyId: familyId,
      );

  ProgrammeSetup runSetup(
    ProgrammeGoalType goal,
    String familyId, {
    RunDistanceGoal runGoal = RunDistanceGoal.marathon,
    ProgrammeLevel level = ProgrammeLevel.intermediate,
    EquipmentTier equipment = EquipmentTier.fullGym,
    Set<int> available = const {1, 2, 3, 4, 5, 6, 7},
    Set<int> preferredStrength = const {},
    int? preferredLongDay,
    DateTime? eventDate,
    int maxSessionMinutes = 90,
    double currentWeeklyRunKm = 0,
    int? recentRaceTimeSec,
    double? recentRaceDistanceKm,
  }) =>
      ProgrammeSetup(
        goalType: goal,
        runGoal: runGoal,
        level: level,
        equipment: equipment,
        availableWeekdays: available,
        preferredStrengthDays: preferredStrength,
        preferredLongDay: preferredLongDay,
        eventDate: eventDate,
        maxSessionMinutes: maxSessionMinutes,
        startDate: start,
        familyId: familyId,
        currentWeeklyRunKm: currentWeeklyRunKm,
        recentRaceTimeSec: recentRaceTimeSec,
        recentRaceDistanceKm: recentRaceDistanceKm,
      );

  group('catalogue', () {
    test('lists every gym template family plus three cited research families', () {
      expect(ProgrammeCatalogue.all.length, kProgramTemplates.length + 3);
      expect(ProgrammeCatalogue.gymFamilies.length, kProgramTemplates.length);
      for (final template in kProgramTemplates) {
        final family = ProgrammeCatalogue.byId('gym-${template.id}')!;
        expect(family.name, template.name);
        expect(family.template, same(template));
      }
      for (final family in ProgrammeCatalogue.researchFamilies) {
        expect(t.programmeFamilySourceNote(family.id), isNotEmpty);
        expect(t.programmeFamilySummary(family.id), isNotEmpty);
        expect(t.programmeFamilyDescription(family.id), isNotEmpty);
        expect(family.name, isNot(contains('Soleus starter')));
      }
      expect(ProgrammeCatalogue.researchFamilies.map((f) => f.name),
          containsAll(['3 Quality Runs + 2 Lifts', '80/20 Distance + Maintenance Lifts', '2Q-Style Performance']));
    });

    test('filters and ranks families by goal, distance and profile', () {
      final strength = ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.strength, preferredDays: 3);
      expect(strength.every((f) => f.isGym), isTrue);
      expect(strength.length, kProgramTemplates.length);
      expect(strength.first.template!.days.length, 3);

      final running = ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.running, runGoal: RunDistanceGoal.marathon);
      expect(running.map((f) => f.id), ['research-80-20', 'research-2q']);
      final running5k = ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.running, runGoal: RunDistanceGoal.fiveK);
      expect(running5k.map((f) => f.id), ['research-2q', 'research-80-20']);
      final hybrid = ProgrammeCatalogue.rankedFamilies(goalType: ProgrammeGoalType.hybrid);
      expect(hybrid.map((f) => f.id), ['research-3q2l', 'research-80-20', 'research-2q']);

      expect(ProgrammeCatalogue.suggestGoalForProfile(disciplines: {'lift'}, aim: 'strength'),
          ProgrammeGoalType.strength);
      expect(ProgrammeCatalogue.suggestGoalForProfile(disciplines: {'run'}, aim: 'distance'),
          ProgrammeGoalType.running);
      expect(ProgrammeCatalogue.suggestGoalForProfile(disciplines: {'lift', 'run'}, aim: 'both'),
          ProgrammeGoalType.hybrid);
    });
  });

  group('gym families', () {
    test('every gym template generates a valid phased programme with library routines and different levels', () {
      for (final family in ProgrammeCatalogue.gymFamilies) {
        final result = generate(gymSetup(family.id));
        final programme = result.programme;
        expect(programme.id, startsWith('gen-'));
        expect(programme.familyId, family.id);
        expect(programme.goal, 'strength:generalBase');
        expect(programme.level, 'intermediate');
        expect(programme.startDate, start);
        expect(programme.generatedAt, fixedNow.toUtc());
        expect(programme.source, contains('generated by Soleus rules'));
        expect(programme.licence, contains('Soleus-generated'));
        expect(programme.weeks, hasLength(8));
        expect(programme.weeks.map((w) => w.phase).toSet(), {'Accumulation', 'Intensification', 'Deload'});
        expect(programme.weeks.last.phase, 'Deload');
        expect(result.weeks, hasLength(8));
        expect(result.routines, isNotEmpty);
        expect(result.runSessions, isEmpty);
        expect(programme.setup['familyId'], family.id);
        final routineIds = result.routines.map((r) => r.id).toSet();
        for (final week in programme.weeks) {
          var sessions = 0;
          for (final slots in week.days.values) {
            expect(slots, hasLength(1), reason: 'generator never prescribes doubles');
            for (final slot in slots) {
              sessions++;
              expect(slot.isStrength, isTrue);
              expect(routineIds, contains(slot.routineId));
              expect(slot.plannedOverrides, isNotEmpty);
              expect(slot.manualTargets, isEmpty);
            }
          }
          expect(sessions, greaterThan(0));
        }
        for (final routine in result.routines) {
          expect(routine.group, contains(family.name));
          expect(routine.exerciseIds, isNotEmpty);
          expect(routine.plan, isNotEmpty);
          expect(routine.exerciseIds.every((id) => kExercises.any((e) => e.id == id)), isTrue);
        }
        expect(result.warnings.where((w) => w.code == ProgrammeWarningCode.exerciseNotInCatalog), isEmpty,
            reason: '${family.name} template names should resolve');
      }
    });

    test('level changes strength sets and total volume', () {
      final beginner = generate(gymSetup('gym-fullbody', level: ProgrammeLevel.beginner));
      final advanced = generate(gymSetup('gym-fullbody', level: ProgrammeLevel.advanced));
      int sets(Iterable<Routine> routines) =>
          routines.fold(0, (sum, r) => sum + r.sets.values.fold(0, (a, b) => a + b));
      expect(sets(advanced.routines), greaterThan(sets(beginner.routines)));
      expect(beginner.programme.id, isNot(advanced.programme.id));
    });

    test('bodyweight and home equipment substitute missing gym exercises', () {
      final bodyweight = generate(gymSetup('gym-fullbody').copyWithEquipment(EquipmentTier.bodyweight));
      expect(bodyweight.routines, isNotEmpty);
      for (final routine in bodyweight.routines) {
        for (final id in routine.exerciseIds) {
          final exercise = kExercises.firstWhere((e) => e.id == id);
          expect(exercise.equipment, 'Bodyweight', reason: '${exercise.name} should be bodyweight');
        }
      }
      expect(bodyweight.warnings.any((w) => w.code == ProgrammeWarningCode.equipmentSubstituted || w.code == ProgrammeWarningCode.noEquipmentSubstitute), isTrue);

      final home = generate(gymSetup('gym-fullbody').copyWithEquipment(EquipmentTier.home));
      const homeEquipment = {'Bodyweight', 'Dumbbell', 'Kettlebell', 'Band', 'Weighted'};
      for (final routine in home.routines) {
        for (final id in routine.exerciseIds) {
          final exercise = kExercises.firstWhere((e) => e.id == id);
          expect(homeEquipment, contains(exercise.equipment));
        }
      }
      expect(home.warnings.any((w) => w.code == ProgrammeWarningCode.equipmentSubstituted), isTrue);
    });
  });

  group('research running and hybrid families', () {
    test('running and hybrid goals generate valid phased plans with run sessions and targets', () {
      final cases = <(ProgrammeGoalType, String, RunDistanceGoal)>[
        (ProgrammeGoalType.running, 'research-80-20', RunDistanceGoal.generalBase),
        (ProgrammeGoalType.running, 'research-80-20', RunDistanceGoal.marathon),
        (ProgrammeGoalType.running, 'research-2q', RunDistanceGoal.tenK),
        (ProgrammeGoalType.hybrid, 'research-3q2l', RunDistanceGoal.tenK),
        (ProgrammeGoalType.hybrid, 'research-80-20', RunDistanceGoal.halfMarathon),
        (ProgrammeGoalType.hybrid, 'research-2q', RunDistanceGoal.fiveK),
      ];
      for (final (goal, familyId, runGoal) in cases) {
        final result = generate(runSetup(goal, familyId, runGoal: runGoal));
        final programme = result.programme;
        expect(programme.familyId, familyId);
        expect(programmeNameMatches(programme.name, familyId), isTrue, reason: programme.name);
        expect(result.runSessions, isNotEmpty);
        expect(result.weeks.length, programme.weeks.length);
        expect(programme.weeks.map((w) => w.phase), containsAll(['Base', 'Build', 'Peak', 'Taper']));
        expect(programme.weeks.last.phase, 'Taper');
        expect(result.runSessions.every((t) => t.isValid && t.purpose != null), isTrue);
        final routineIds = result.routines.map((r) => r.id).toSet();
        final templateIds = result.runSessions.map((t) => t.id).toSet();
        for (final week in programme.weeks) {
          expect(week.targetKm, isNotNull);
          expect(week.targetKm!, greaterThan(0));
          expect(week.targetKm!, lessThan(120), reason: 'no elite mileage');
          var runSlots = 0;
          var strengthSlots = 0;
          for (final slots in week.days.values) {
            expect(slots.length, lessThanOrEqualTo(1));
            for (final slot in slots) {
              if (slot.isRun) {
                runSlots++;
                expect(templateIds, contains(slot.runSessionId));
              } else if (slot.isStrength) {
                strengthSlots++;
                expect(routineIds, contains(slot.routineId));
                expect(slot.plannedOverrides, isNotEmpty);
              }
            }
          }
          expect(runSlots, lessThanOrEqualTo(6));
          expect(runSlots, greaterThan(0));
          // Strength follows the family definition only: 80/20 and
          // hybrid-kind families (3Q2L) always include lifts; pure-run
          // families (2Q) never do — whatever goalType the setup carries.
          final definesLifts = familyId == 'research-80-20' || familyId == 'research-3q2l';
          if (!definesLifts) {
            expect(strengthSlots, 0);
          } else {
            expect(strengthSlots, greaterThan(0));
          }
        }
        if (familyId != 'research-80-20' && familyId != 'research-3q2l') {
          expect(result.routines, isEmpty);
        } else {
          expect(result.routines, isNotEmpty);
        }
        expect(result.routines.every((r) => r.group.contains('·')), isTrue);
        expect(result.runSessions.every((t) => t.source!.contains(programme.name.split(' · ').first)), isTrue);
        expect(result.sourceNotes, isNotEmpty);
        expect(programme.notes, contains('Training suggestion'));
        expect(result.warnings.where((w) => t.programmeWarning(w).contains('doubles')), isEmpty);
      }
    });

    test('quality-session caps hold for every level and goal', () {
      for (final level in ProgrammeLevel.values) {
        for (final goal in RunDistanceGoal.values) {
          for (final familyId in ['research-80-20', 'research-2q']) {
            final result = generate(runSetup(ProgrammeGoalType.running, familyId,
                runGoal: goal, level: level, available: {1, 2, 3, 4, 5, 6, 7}));
            for (final week in result.programme.weeks) {
              final runSlots = week.days.values.expand((s) => s).where((s) => s.isRun).length;
              expect(runSlots, lessThanOrEqualTo(6));
              final qualitySlots = week.days.values
                  .expand((s) => s)
                  .where((s) => s.isRun)
                  .where((s) {
                final template = result.runSessions.firstWhere((t) => t.id == s.runSessionId);
                return template.purpose == RunSessionPurpose.threshold ||
                    template.purpose == RunSessionPurpose.vo2max ||
                    template.purpose == RunSessionPurpose.marathonPace;
              }).length;
              expect(qualitySlots, lessThanOrEqualTo(familyId == 'research-2q' ? 2 : 2));
            }
          }
        }
      }
    });

    test('event date fits phases backwards and short plans keep taper', () {
      final shortPlan = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.fiveK,
        eventDate: start.add(const Duration(days: 27)),
      ));
      expect(shortPlan.programme.weeks, hasLength(4));
      expect(shortPlan.programme.weeks.map((w) => w.phase), ['Base', 'Build', 'Peak', 'Taper']);
      expect(shortPlan.programme.weeks.last.phase, 'Taper');

      final longPlan = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.marathon,
        eventDate: start.add(const Duration(days: 69)),
      ));
      // 70 days inclusive -> 10 weeks.
      expect(longPlan.programme.weeks, hasLength(10));
      expect(longPlan.programme.weeks.last.phase, 'Taper');

      final pastEvent = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.tenK,
        eventDate: start.subtract(const Duration(days: 7)),
      ));
      expect(pastEvent.programme.weeks, hasLength(12));
      expect(pastEvent.warnings.any((w) => w.code == ProgrammeWarningCode.eventDateBeforeStart), isTrue);

      final clamped = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.generalBase,
        eventDate: start.add(const Duration(days: 400)),
      ));
      expect(clamped.programme.weeks, hasLength(24));
      expect(clamped.warnings.any((w) => w.code == ProgrammeWarningCode.eventDateFitted && w.weeks == 24), isTrue);
    });

    test('recovery and taper weeks lower volume while build/peak progress', () {
      final result = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.marathon,
        level: ProgrammeLevel.advanced,
      ));
      final weeks = result.programme.weeks;
      expect(weeks.any((w) => w.phase == 'Recovery'), isTrue);
      final peak = weeks.where((w) => w.phase == 'Peak').map((w) => w.targetKm!).reduce((a, b) => a > b ? a : b);
      final taper = weeks.last.targetKm!;
      final recovery = weeks.firstWhere((w) => w.phase == 'Recovery').targetKm!;
      expect(peak, greaterThan(weeks.first.targetKm!));
      expect(taper, lessThan(peak));
      expect(recovery, lessThan(peak));
    });

    test('preferred long and strength days are respected and spacing clashes warn', () {
      final spaced = generate(runSetup(
        ProgrammeGoalType.hybrid,
        'research-3q2l',
        runGoal: RunDistanceGoal.tenK,
        preferredLongDay: 7,
        preferredStrength: {2, 5},
      ));
      expect(spaced.programme.weeks.first.slotsOn(7).single.isRun, isTrue);
      expect(spaced.programme.weeks.first.slotsOn(2).single.isStrength, isTrue);
      expect(spaced.programme.weeks.first.slotsOn(5).single.isStrength, isTrue);
      expect(spaced.warnings.any((w) => w.code == ProgrammeWarningCode.strengthBeforeKeyRun), isFalse);

      final clashing = generate(runSetup(
        ProgrammeGoalType.hybrid,
        'research-3q2l',
        runGoal: RunDistanceGoal.tenK,
        preferredLongDay: 2,
        preferredStrength: {1, 5},
      ));
      expect(clashing.programme.weeks.first.slotsOn(2).single.isRun, isTrue);
      expect(clashing.programme.weeks.first.slotsOn(1).single.isStrength, isTrue);
      expect(clashing.warnings.any((w) => w.code == ProgrammeWarningCode.strengthBeforeKeyRun), isTrue);
    });

    test('limited available days reduce sessions instead of adding doubles', () {
      final limited = generate(runSetup(
        ProgrammeGoalType.hybrid,
        'research-3q2l',
        available: {1, 3, 5},
        preferredStrength: {1, 5},
      ));
      expect(limited.programme.weeks.first.days.values.every((slots) => slots.length == 1), isTrue);
      expect(limited.programme.weeks.first.days.keys.toSet().difference({1, 3, 5}), isEmpty);
      const reductionCodes = {
        ProgrammeWarningCode.strengthReducedFromTo,
        ProgrammeWarningCode.runningSessionsReduced,
        ProgrammeWarningCode.strengthReducedTo,
        ProgrammeWarningCode.preferredStrengthUnavailable,
      };
      expect(limited.warnings.any((w) => reductionCodes.contains(w.code)), isTrue);
    });

    test('max session time caps durations and empty availability falls back with warning', () {
      final capped = generate(runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.marathon,
        maxSessionMinutes: 30,
      ));
      expect(capped.warnings.any((w) => w.code == ProgrammeWarningCode.sessionMinutesCapped && w.minutes == 30), isTrue);
      for (final week in capped.weeks) {
        for (final session in week.sessions) {
          if (session.kind == 'run') expect(session.estimatedMinutes, lessThanOrEqualTo(30));
        }
      }

      final emptyDays = generate(runSetup(
        ProgrammeGoalType.running,
        'research-2q',
        runGoal: RunDistanceGoal.fiveK,
        available: const {},
      ));
      expect(emptyDays.programme.weeks.first.days, isNotEmpty);
      expect(emptyDays.warnings.any((w) => w.code == ProgrammeWarningCode.noAvailableWeekdays), isTrue);
    });
  });

  group('setup suggestion and determinism', () {
    test('history prefill derives volume, frequency, pace and level', () {
      final now = DateTime(2026, 12, 28, 12);
      final runs = <RunSummary>[
        RunSummary(
          id: 'r1',
          start: now.subtract(const Duration(days: 1)),
          sport: RunSport.run,
          type: RunType.base,
          name: '',
          distanceM: 10000,
          movingSec: 3000,
        ),
        RunSummary(
          id: 'r2',
          start: now.subtract(const Duration(days: 4)),
          sport: RunSport.run,
          type: RunType.base,
          name: '',
          distanceM: 8000,
          movingSec: 2400,
        ),
        RunSummary(
          id: 'r3',
          start: now.subtract(const Duration(days: 9)),
          sport: RunSport.run,
          type: RunType.base,
          name: '',
          distanceM: 6000,
          movingSec: 1800,
        ),
        RunSummary(
          id: 'r4',
          start: now.subtract(const Duration(days: 15)),
          sport: RunSport.run,
          type: RunType.base,
          name: '',
          distanceM: 6000,
          movingSec: 1800,
        ),
      ];
      final sessions = <LoggedSession>[
        LoggedSession(now.subtract(const Duration(days: 2)), 3600, const []),
        LoggedSession(now.subtract(const Duration(days: 5)), 3600, const []),
        LoggedSession(now.subtract(const Duration(days: 12)), 3600, const []),
        LoggedSession(now.subtract(const Duration(days: 19)), 3600, const []),
        LoggedSession(now.subtract(const Duration(days: 30)), 3600, const []),
      ];
      final suggestion = ProgrammeGenerator.suggestSetup(
        sessions: sessions,
        runs: runs,
        now: now,
        disciplines: {'lift', 'run'},
        aim: 'both',
      );
      expect(suggestion.goalType, ProgrammeGoalType.hybrid);
      expect(suggestion.currentWeeklyRunKm, closeTo(7.5, 0.01));
      expect(suggestion.currentRunDaysPerWeek, 1);
      expect(suggestion.currentLiftDaysPerWeek, 1);
      expect(suggestion.recentPaceSecPerKm, 300);
      expect(suggestion.recentRaceDistanceKm, 10);
      expect(suggestion.recentRaceTimeSec, 3000);
      expect(suggestion.level, ProgrammeLevel.beginner);

      final empty = ProgrammeGenerator.suggestSetup(
        sessions: const [],
        runs: const [],
        now: now,
        disciplines: {'run'},
        aim: 'distance',
      );
      expect(empty.goalType, ProgrammeGoalType.running);
      expect(empty.level, ProgrammeLevel.beginner);
      expect(empty.currentWeeklyRunKm, 0);
      expect(empty.recentPaceSecPerKm, isNull);
      expect(empty.recentRaceTimeSec, isNull);
    });

    test('same inputs produce stable IDs and output; changes change the ID', () {
      final setup = runSetup(ProgrammeGoalType.hybrid, 'research-80-20', runGoal: RunDistanceGoal.halfMarathon);
      final a = generate(setup);
      final b = generate(setup);
      expect(a.programme.id, b.programme.id);
      expect(a.programme.toJson(), b.programme.toJson());
      expect(a.routines.map((r) => r.id), b.routines.map((r) => r.id));
      expect(a.runSessions.map((t) => t.id), b.runSessions.map((t) => t.id));

      final changed = generate(runSetup(ProgrammeGoalType.hybrid, 'research-80-20',
          runGoal: RunDistanceGoal.halfMarathon, level: ProgrammeLevel.advanced));
      expect(changed.programme.id, isNot(a.programme.id));
    });

    test('unknown or incompatible family falls back with a warning', () {
      final unknown = ProgrammeSetup(
        goalType: ProgrammeGoalType.strength,
        startDate: start,
        familyId: 'no-such-family',
      );
      final result = generate(unknown);
      expect(result.programme.familyId, isNotNull);
      expect(result.warnings.any((w) => w.code == ProgrammeWarningCode.unknownFamily), isTrue);

      final incompatible = ProgrammeSetup(
        goalType: ProgrammeGoalType.strength,
        startDate: start,
        familyId: 'research-80-20',
      );
      final fallback = generate(incompatible);
      expect(fallback.family.isGym, isTrue);
      expect(fallback.warnings.any((w) => w.code == ProgrammeWarningCode.familyGoalMismatch), isTrue);
    });

    test('generation IDs and warning codes are locale-independent', () {
      final setup = runSetup(
        ProgrammeGoalType.running,
        'research-80-20',
        runGoal: RunDistanceGoal.marathon,
        maxSessionMinutes: 30,
      );
      final enResult = generate(setup);
      setAppLanguage('es');
      final esResult = generate(setup);
      expect(esResult.programme.id, enResult.programme.id);
      expect(esResult.routines.map((r) => r.id), enResult.routines.map((r) => r.id));
      expect(esResult.runSessions.map((r) => r.id), enResult.runSessions.map((r) => r.id));
      expect(esResult.warnings.map((w) => w.code), enResult.warnings.map((w) => w.code));
      final capped = esResult.warnings.firstWhere((w) => w.code == ProgrammeWarningCode.sessionMinutesCapped);
      expect(t.programmeWarning(capped), 'La duración de las sesiones se limitó a 30 minutos.');
      expect(esResult.programme.name, contains('semanas'));
      expect(t.programmeFamilySummary('research-80-20'),
          'Ideal para ganar volumen aeróbico con carreras fáciles en su mayoría.');
      expect(t.programmeFamilyDescription('research-80-20'), isNot(contains('sessions. plus')));
    });
  });

  group('FitState integration', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      await fit.resetAllData();
    });

    test('generate and save stores reusable library entries, activates and persists', () async {
      final setup = ProgrammeSetup(
        goalType: ProgrammeGoalType.hybrid,
        runGoal: RunDistanceGoal.tenK,
        level: ProgrammeLevel.intermediate,
        equipment: EquipmentTier.fullGym,
        availableWeekdays: const {1, 2, 3, 4, 5, 6, 7},
        preferredLongDay: 7,
        preferredStrengthDays: const {2, 5},
        maxSessionMinutes: 75,
        startDate: start,
      );
      final result = fit.generateAndSaveProgramme(setup, now: fixedNow);
      expect(result.programme.familyId, 'research-3q2l');
      expect(fit.activeProgrammeId, result.programme.id);
      expect(fit.programmeById(result.programme.id), isNotNull);
      for (final routine in result.routines) {
        expect(fit.routineById(routine.id), isNotNull);
        expect(routine.group, contains('Hybrid 10K · 3+2'));
      }
      for (final template in result.runSessions) {
        expect(fit.intervalTemplateById(template.id), isNotNull);
        expect(template.source, contains('Hybrid 10K'));
      }
      final beforeRoutines = fit.routines.length;
      final beforeTemplates = fit.intervalTemplates.length;
      final beforeProgrammes = fit.programmes.length;

      fit.persistNow();
      fit.loadFromStore();
      expect(fit.programmeById(result.programme.id), isNotNull);
      expect(fit.activeProgrammeId, result.programme.id);
      expect(fit.programmeById(result.programme.id)!.weeks.first.targetKm, greaterThan(0));
      expect(fit.programmeById(result.programme.id)!.weeks.first.slotsOn(7).single.isRun, isTrue);
      expect(fit.routines.length, beforeRoutines);
      expect(fit.intervalTemplates.length, beforeTemplates);
      expect(fit.programmes.length, beforeProgrammes);

      // Regenerating the same inputs replaces instead of duplicating.
      fit.generateAndSaveProgramme(setup, now: fixedNow);
      expect(fit.routines.length, beforeRoutines);
      expect(fit.intervalTemplates.length, beforeTemplates);
      expect(fit.programmes.length, beforeProgrammes);

      final backup = fit.toJson();
      await fit.resetAllData();
      fit.applyBackup(backup);
      expect(fit.programmeById(result.programme.id), isNotNull);
      expect(fit.activeProgrammeId, result.programme.id);
      expect(fit.routineById(result.routines.first.id), isNotNull);
      expect(fit.intervalTemplateById(result.runSessions.first.id), isNotNull);

      final suggestion = fit.suggestProgrammeSetup(now: fixedNow);
      expect(suggestion.goalType, ProgrammeGoalType.strength);
    });
  });
}

extension on ProgrammeSetup {
  ProgrammeSetup copyWithEquipment(EquipmentTier value) => ProgrammeSetup(
        goalType: goalType,
        runGoal: runGoal,
        eventDate: eventDate,
        level: level,
        recentRaceTimeSec: recentRaceTimeSec,
        recentRaceDistanceKm: recentRaceDistanceKm,
        currentWeeklyRunKm: currentWeeklyRunKm,
        currentRunDaysPerWeek: currentRunDaysPerWeek,
        currentLiftDaysPerWeek: currentLiftDaysPerWeek,
        availableWeekdays: availableWeekdays,
        preferredLongDay: preferredLongDay,
        preferredStrengthDays: preferredStrengthDays,
        maxSessionMinutes: maxSessionMinutes,
        equipment: value,
        startDate: startDate,
        familyId: familyId,
      );
}

bool programmeNameMatches(String name, String familyId) {
  final family = ProgrammeCatalogue.byId(familyId)!;
  return name.contains(family.name);
}
