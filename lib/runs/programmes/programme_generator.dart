import 'dart:math' as math;

import '../../catalog/program_templates.dart';
import '../../l10n/l10n.dart';
import '../../models/exercise.dart';
import '../../models/workout.dart';
import '../../services/exercise_match.dart';
import '../intervals/interval_model.dart';
import '../store/run_store.dart';
import 'programme_catalogue.dart';
import 'programme_model.dart';

class ProgrammeSetupSuggestion {
  const ProgrammeSetupSuggestion({
    required this.goalType,
    required this.level,
    required this.currentWeeklyRunKm,
    required this.currentRunDaysPerWeek,
    required this.currentLiftDaysPerWeek,
    this.recentPaceSecPerKm,
    this.recentRaceTimeSec,
    this.recentRaceDistanceKm,
    this.recentRunDate,
  });

  final ProgrammeGoalType goalType;
  final ProgrammeLevel level;
  final double currentWeeklyRunKm;
  final int currentRunDaysPerWeek;
  final int currentLiftDaysPerWeek;
  final int? recentPaceSecPerKm;
  final int? recentRaceTimeSec;
  final double? recentRaceDistanceKm;
  final DateTime? recentRunDate;
}

class GeneratedSessionPreview {
  const GeneratedSessionPreview({
    required this.weekday,
    required this.kind,
    required this.title,
    required this.estimatedMinutes,
    this.purpose,
  });

  final int weekday;
  final String kind;
  final String title;
  final int estimatedMinutes;
  final String? purpose;
}

class GeneratedWeekPreview {
  const GeneratedWeekPreview({
    required this.weekIndex,
    required this.phase,
    required this.sessions,
    this.targetRunKm,
  });

  final int weekIndex;
  final String phase;
  final List<GeneratedSessionPreview> sessions;
  final double? targetRunKm;

  int get estimatedMinutes => sessions.fold(0, (sum, session) => sum + session.estimatedMinutes);
}

class ProgrammeGenerationResult {
  const ProgrammeGenerationResult({
    required this.family,
    required this.programme,
    required this.routines,
    required this.runSessions,
    required this.warnings,
    required this.sourceNotes,
    required this.weeks,
  });

  final ProgrammeFamily family;
  final Programme programme;
  final List<Routine> routines;
  final List<IntervalTemplate> runSessions;
  final List<String> warnings;
  final List<String> sourceNotes;
  final List<GeneratedWeekPreview> weeks;

  int get estimatedTotalMinutes => weeks.fold(0, (sum, week) => sum + week.estimatedMinutes);
}

enum _RunKind { easy, recovery, threshold, vo2max, marathonPace, longRun }

class _RunRole {
  const _RunRole(this.key, this.kind);
  final String key;
  final _RunKind kind;
}

class _WeekSpec {
  const _WeekSpec(this.phase, {this.deload = false, this.volumeFactor = 1});
  final String phase;
  final bool deload;
  final double volumeFactor;
}

class _DayRoutine {
  const _DayRoutine({required this.id, required this.estimatedMinutes});
  final String id;
  final int estimatedMinutes;
}

class _ExerciseBook {
  _ExerciseBook({
    required this.catalog,
    required this.equipment,
    required this.level,
    required this.warnings,
  });

  final List<Exercise> catalog;
  final EquipmentTier equipment;
  final ProgrammeLevel level;
  final Set<String> warnings;

  Exercise? resolve(String name) {
    final original = _find(name);
    if (original == null) {
      warnings.add('Exercise "$name" is not in the catalog and was skipped.');
      return null;
    }
    if (_equipmentAllowed(original.equipment)) return original;
    final replacement = _substitute(original);
    if (replacement == null) {
      warnings.add(
          'No ${_equipmentLabel(equipment)} substitute for ${original.name}; it was skipped.');
      return null;
    }
    warnings.add(
        'Substituted ${original.name} with ${replacement.name} for the ${_equipmentLabel(equipment)} equipment tier.');
    return replacement;
  }

  String _norm(String text) => text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  String _equipmentLabel(EquipmentTier tier) => switch (tier) {
        EquipmentTier.fullGym => 'full gym',
        EquipmentTier.home => 'home',
        EquipmentTier.bodyweight => 'bodyweight',
      };

  Exercise? _find(String name) {
    final needle = _norm(name);
    for (final exercise in catalog) {
      if (_norm(exercise.name) == needle || _norm(exercise.id) == needle) return exercise;
      for (final alias in exercise.aliases) {
        if (_norm(alias) == needle) return exercise;
      }
    }
    return matchExercise(name, catalog);
  }

  bool _equipmentAllowed(String value) => switch (equipment) {
        EquipmentTier.fullGym => true,
        EquipmentTier.home => const {
            'Bodyweight',
            'Dumbbell',
            'Kettlebell',
            'Band',
            'Weighted',
          }.contains(value),
        EquipmentTier.bodyweight => value == 'Bodyweight',
      };

  Exercise? _substitute(Exercise original) {
    final allowed = catalog.where((exercise) => _equipmentAllowed(exercise.equipment)).toList();
    if (allowed.isEmpty) return null;
    var pool = allowed.where((exercise) => exercise.primary == original.primary).toList();
    if (pool.isEmpty) {
      pool = allowed
          .where((exercise) =>
              exercise.secondary.contains(original.primary) ||
              original.secondary.contains(exercise.primary))
          .toList();
    }
    if (pool.isEmpty) pool = allowed;
    final target = switch (level) {
      ProgrammeLevel.beginner => 0,
      ProgrammeLevel.intermediate => 1,
      ProgrammeLevel.advanced => 2,
    };
    int rank(String difficulty) => switch (difficulty) {
          'Beginner' => 0,
          'Intermediate' => 1,
          _ => 2,
        };
    pool.sort((a, b) {
      final ga = a.primary == original.primary ? 1 : 0;
      final gb = b.primary == original.primary ? 1 : 0;
      if (ga != gb) return gb - ga;
      final sa = a.secondary.where(original.secondary.contains).length;
      final sb = b.secondary.where(original.secondary.contains).length;
      if (sa != sb) return sb - sa;
      final da = (rank(a.difficulty) - target).abs();
      final db = (rank(b.difficulty) - target).abs();
      if (da != db) return da - db;
      return a.id.compareTo(b.id);
    });
    return pool.first;
  }
}

class ProgrammeGenerator {
  ProgrammeGenerator._();

  static ProgrammeGenerationResult generate({
    required ProgrammeSetup setup,
    required List<Exercise> catalog,
    String Function(String id)? modeOf,
    DateTime? now,
  }) {
    final warnings = <String>{};
    final generatedAt = (now ?? DateTime.now()).toUtc();
    final start = _day(setup.startDate ?? now ?? DateTime.now());
    final available = _effectiveAvailable(setup, warnings);
    final ranked = ProgrammeCatalogue.rankedFamilies(
      goalType: setup.goalType,
      runGoal: setup.runGoal,
      preferredDays: available.length,
      equipment: setup.equipment,
    );
    ProgrammeFamily? selected =
        setup.familyId == null ? null : ProgrammeCatalogue.byId(setup.familyId!);
    if (selected != null && !selected.appliesTo(setup.goalType)) {
      warnings.add(
          'Family ${selected.name} does not support ${setup.goalType.name} goals; using the best match instead.');
      selected = null;
    } else if (setup.familyId != null && selected == null) {
      warnings.add('Unknown programme family "${setup.familyId}"; using the best match instead.');
    }
    selected ??= ranked.isEmpty ? ProgrammeCatalogue.gymFamilies.first : ranked.first;
    final family = selected;

    final weeks = _planWeeks(family, setup, start, warnings);
    final specs = family.isGym ? _gymWeeks(weeks) : _runWeeks(weeks);
    final planHash = _stableHash(_setupKey(setup, family.id, start, weeks));
    final programmeId = 'gen-${family.id}-$planHash';
    final goalLabel = programmeGoalLabel(setup.goalType, setup.runGoal);
    final programmeName = family.isGym
        ? '${family.name} · $weeks weeks'
        : '$goalLabel · ${family.name} · $weeks weeks';
    final planGroup = family.isGym ? family.name : '$goalLabel · ${family.shortName}';
    final book = _ExerciseBook(
      catalog: catalog,
      equipment: setup.equipment,
      level: setup.level,
      warnings: warnings,
    );
    final routines = <String, Routine>{};
    final runSessions = <String, IntervalTemplate>{};
    final programmeWeeks = <ProgrammeWeek>[];
    final weekPreviews = <GeneratedWeekPreview>[];

    if (family.isGym) {
      final template = family.template!;
      final pickedDays = _pickGymDays(template, available, setup.preferredStrengthDays, warnings);
      final dayCount = pickedDays.length;
      final phases = <String>[];
      for (final spec in specs) {
        if (!phases.contains(spec.phase)) phases.add(spec.phase);
      }
      final phaseRoutines = <String, List<_DayRoutine>>{};
      for (final phase in phases) {
        final phaseList = <_DayRoutine>[];
        final seenContent = <String, _DayRoutine>{};
        for (var i = 0; i < dayCount; i++) {
          final day = template.days[i];
          final resolved = <(Exercise, int)>[];
          for (final (exerciseName, templateSets) in day.exercises) {
            final exercise = book.resolve(exerciseName);
            if (exercise == null) continue;
            if (resolved.any((entry) => entry.$1.id == exercise.id)) continue;
            final base = _levelSets(templateSets, setup.level);
            final sets = _phaseStrengthSets(base, phase);
            resolved.add((exercise, sets));
          }
          if (resolved.isEmpty) continue;
          final contentKey = resolved.map((entry) => '${entry.$1.id}:${entry.$2}').join(',');
          var dayRoutine = seenContent[contentKey];
          if (dayRoutine == null) {
            final id = 'gen-$planHash-${_slug(phase)}-${_slug(day.name)}-$i';
            final reps = _strengthReps(setup.level, phase);
            final routine = _strengthRoutine(
              id: id,
              name: '${day.name} · $phase',
              group: '$planGroup · $phase',
              exercises: resolved,
              reps: reps,
              modeOf: modeOf,
            );
            routines[id] = routine;
            dayRoutine = _DayRoutine(
              id: id,
              estimatedMinutes: _strengthMinutes(resolved),
            );
            seenContent[contentKey] = dayRoutine;
          }
          phaseList.add(dayRoutine);
        }
        phaseRoutines[phase] = phaseList;
      }

      for (var wi = 0; wi < specs.length; wi++) {
        final spec = specs[wi];
        final dayRoutines = phaseRoutines[spec.phase] ?? const <_DayRoutine>[];
        final days = <int, List<ProgrammeSlot>>{};
        final previews = <GeneratedSessionPreview>[];
        for (var i = 0; i < dayRoutines.length && i < pickedDays.length; i++) {
          final dayRoutine = dayRoutines[i];
          final routine = routines[dayRoutine.id]!;
          final weekday = pickedDays[i];
          final overrides = <String, List<PlannedSet>>{
            for (final entry in routine.plan.entries) entry.key: [...entry.value],
          };
          days[weekday] = [
            ProgrammeSlot.routine(dayRoutine.id, plannedOverrides: overrides),
          ];
          previews.add(GeneratedSessionPreview(
            weekday: weekday,
            kind: 'strength',
            title: routine.name,
            estimatedMinutes: dayRoutine.estimatedMinutes,
          ));
        }
        previews.sort((a, b) => a.weekday.compareTo(b.weekday));
        programmeWeeks.add(ProgrammeWeek(phase: spec.phase, days: days));
        weekPreviews.add(GeneratedWeekPreview(
          weekIndex: wi,
          phase: spec.phase,
          sessions: previews,
        ));
      }
    } else {
      final schedule = _scheduleRunPlan(
        setup: setup,
        family: family,
        available: available,
        warnings: warnings,
      );
      final runRoles = schedule.runRoles;
      final qualityRoles = schedule.qualityRoles;
      final easyRoles = schedule.easyRoles;
      final runAssignments = schedule.runAssignments;
      final strengthDays = schedule.strengthDays;

      final baseWeeklyKm = _baseWeeklyKm(setup, family);
      final goalWeeklyKm = _goalTableKm(setup, family);
      final maxWeeklyKm = goalWeeklyKm * 1.25;
      // Progressive base: week 1 starts at the fitness-clamped base, and the
      // base ramps linearly to the goal table value by the last pre-taper
      // week. Phase volume factors (incl. recovery cutbacks and taper) then
      // apply on top of the ramped base each week.
      final taperStart = specs.indexWhere((s) => s.phase == 'Taper');
      final rampDenom = (taperStart < 0 ? specs.length : taperStart) - 1;
      double rampedBase(int wi) {
        if (setup.currentWeeklyRunKm <= 0 || rampDenom <= 0) return goalWeeklyKm;
        final t = (wi.clamp(0, rampDenom)) / rampDenom;
        return baseWeeklyKm + (goalWeeklyKm - baseWeeklyKm) * t;
      }
      final strengthByPhase = <String, List<_DayRoutine>>{};
      final strengthExercises = _maintenanceExercises();
      final strengthRoles = strengthDays.isEmpty
          ? const <String>[]
          : (strengthDays.length == 1 ? const ['Strength A'] : const ['Strength A', 'Strength B']);

      for (var wi = 0; wi < specs.length; wi++) {
        final spec = specs[wi];
        final factor = spec.volumeFactor;
        final weeklyKm = math.min(maxWeeklyKm, rampedBase(wi) * factor);
        final shares = _runShares(family, runRoles, qualityRoles, easyRoles, runGoal: setup.runGoal);
        final days = <int, List<ProgrammeSlot>>{};
        final previews = <GeneratedSessionPreview>[];
        var targetKm = 0.0;
        var capped = false;

        for (final assignment in runAssignments) {
          final role = assignment.$1;
          final weekday = assignment.$2;
          final share = shares[role.key] ?? 0;
          final roleKm = math.max(1.5, weeklyKm * share);
          final pace = _paceSec(role.kind, setup);
          var minutes = ((roleKm * pace) / 60).round();
          // The long run is exempt from the generic session cap up to a
          // goal-based ceiling, otherwise marathon/HM long runs can never
          // reach goal scale under the default 75-minute cap. An explicit
          // user cap (anything other than the default) always wins.
          final maxMinutes = math.max(
            10,
            role.kind == _RunKind.longRun && setup.maxSessionMinutes == kDefaultMaxSessionMinutes
                ? math.max(
                    setup.maxSessionMinutes,
                    switch (setup.runGoal) {
                      RunDistanceGoal.marathon => 180,
                      RunDistanceGoal.halfMarathon => 120,
                      _ => setup.maxSessionMinutes,
                    },
                  )
                : setup.maxSessionMinutes,
          );
          minutes = minutes.clamp(10, maxMinutes);
          if (minutes == maxMinutes && roleKm * pace / 60 > maxMinutes) capped = true;
          final template = _runTemplate(
            id: 'gen-$planHash-${_slug(spec.phase)}-${_runKindKey(role.kind)}-$minutes',
            role: role,
            minutes: minutes,
            phase: spec.phase,
            programmeName: programmeName,
          );
          runSessions[template.id] = template;
          days[weekday] = [ProgrammeSlot.run(template.id)];
          targetKm += minutes * 60 / pace;
          previews.add(GeneratedSessionPreview(
            weekday: weekday,
            kind: 'run',
            title: template.name,
            estimatedMinutes: minutes,
            purpose: template.purpose?.wire,
          ));
        }
        if (capped) {
          warnings.add('Session durations were capped at ${math.max(10, setup.maxSessionMinutes)} minutes.');
        }

        if (strengthDays.isNotEmpty) {
          var routinesForPhase = strengthByPhase[spec.phase];
          if (routinesForPhase == null) {
            routinesForPhase = <_DayRoutine>[];
            for (var i = 0; i < strengthDays.length; i++) {
              final roleName = i < strengthRoles.length ? strengthRoles[i] : 'Strength ${i + 1}';
              final resolved = <(Exercise, int)>[];
              for (final (exerciseName, templateSets) in strengthExercises[i % strengthExercises.length]) {
                final exercise = book.resolve(exerciseName);
                if (exercise == null) continue;
                if (resolved.any((entry) => entry.$1.id == exercise.id)) continue;
                final base = _levelSets(templateSets, setup.level);
                final sets = _phaseStrengthSets(base, spec.phase);
                resolved.add((exercise, sets));
              }
              if (resolved.isEmpty) continue;
              final id = 'gen-$planHash-${_slug(spec.phase)}-${_slug(roleName)}';
              final routine = _strengthRoutine(
                id: id,
                name: '$roleName · ${spec.phase}',
                group: '$planGroup · ${spec.phase}',
                exercises: resolved,
                reps: _strengthReps(setup.level, spec.phase),
                modeOf: modeOf,
              );
              routines[id] = routine;
              routinesForPhase.add(_DayRoutine(
                id: id,
                estimatedMinutes: _strengthMinutes(resolved),
              ));
            }
            strengthByPhase[spec.phase] = routinesForPhase;
          }
          for (var i = 0; i < routinesForPhase.length && i < strengthDays.length; i++) {
            final dayRoutine = routinesForPhase[i];
            final routine = routines[dayRoutine.id]!;
            final weekday = strengthDays[i];
            final overrides = <String, List<PlannedSet>>{
              for (final entry in routine.plan.entries) entry.key: [...entry.value],
            };
            final slots = days.putIfAbsent(weekday, () => []);
            slots.add(ProgrammeSlot.routine(
              dayRoutine.id,
              plannedOverrides: overrides,
            ));
            previews.add(GeneratedSessionPreview(
              weekday: weekday,
              kind: 'strength',
              title: routine.name,
              estimatedMinutes: dayRoutine.estimatedMinutes,
            ));
          }
        }

        previews.sort((a, b) => a.weekday.compareTo(b.weekday));
        final roundedKm = targetKm > 0 ? (targetKm * 10).round() / 10 : null;
        programmeWeeks.add(ProgrammeWeek(phase: spec.phase, days: days, targetKm: roundedKm));
        weekPreviews.add(GeneratedWeekPreview(
          weekIndex: wi,
          phase: spec.phase,
          sessions: previews,
          targetRunKm: roundedKm,
        ));
      }
    }

    final programme = Programme(
      id: programmeId,
      name: programmeName,
      notes: 'Training suggestion — adjust to how you feel. ${family.description}',
      source: family.sourceNote,
      licence: 'Original Soleus-generated structure',
      familyId: family.id,
      goal: '${setup.goalType.name}:${setup.runGoal.name}',
      level: setup.level.name,
      setup: setup.toSetupJson(),
      generatedAt: generatedAt,
      startDate: start,
      weeks: programmeWeeks,
    );
    final sourceNotes = [
      family.sourceNote,
      'Training suggestion — adjust to how you feel; this is not medical advice.',
    ];
    return ProgrammeGenerationResult(
      family: family,
      programme: programme,
      routines: routines.values.toList(growable: false),
      runSessions: runSessions.values.toList(growable: false),
      warnings: warnings.toList(growable: false),
      sourceNotes: sourceNotes,
      weeks: weekPreviews,
    );
  }

  /// Draft setup values from the last 28 days of logged work. All editable.
  static ProgrammeSetupSuggestion suggestSetup({
    required List<LoggedSession> sessions,
    required List<RunSummary> runs,
    required DateTime now,
    required Set<String> disciplines,
    required String aim,
  }) {
    final today = _day(now);
    final windowStart = today.subtract(const Duration(days: 27));
    final windowEnd = today.add(const Duration(days: 1));
    bool inWindow(DateTime day) => !day.isBefore(windowStart) && day.isBefore(windowEnd);

    final recentRuns = [
      for (final run in runs)
        if (inWindow(_day(run.start.toLocal()))) run,
    ]..sort((a, b) => b.start.compareTo(a.start));
    final totalKm = recentRuns.fold<double>(0, (sum, run) => sum + run.distanceM / 1000);
    final runDays = <String>{
      for (final run in recentRuns) _dayString(_day(run.start.toLocal())),
    };
    final recentSessions = [
      for (final session in sessions)
        if (inWindow(_day(session.day))) session,
    ];
    final liftDays = <String>{
      for (final session in recentSessions) _dayString(_day(session.day)),
    };
    final weeklyRunKm = totalKm / 4;
    final runDaysPerWeek = (runDays.length / 4).round();
    final liftDaysPerWeek = (liftDays.length / 4).round();

    final raceCandidate = recentRuns.where((run) => run.distanceM >= 3000 && run.movingSec > 0).firstOrNull;
    final recentPace = raceCandidate == null
        ? null
        : (raceCandidate.movingSec / (raceCandidate.distanceM / 1000)).round();
    final recentRaceKm = raceCandidate == null ? null : (raceCandidate.distanceM / 1000 * 100).round() / 100;
    final recentRaceSec = raceCandidate?.movingSec;

    final level = weeklyRunKm >= 45 || liftDaysPerWeek >= 4
        ? ProgrammeLevel.advanced
        : (weeklyRunKm >= 20 || liftDaysPerWeek >= 2
            ? ProgrammeLevel.intermediate
            : ProgrammeLevel.beginner);
    return ProgrammeSetupSuggestion(
      goalType: ProgrammeCatalogue.suggestGoalForProfile(disciplines: disciplines, aim: aim),
      level: level,
      currentWeeklyRunKm: (weeklyRunKm * 10).round() / 10,
      currentRunDaysPerWeek: runDaysPerWeek,
      currentLiftDaysPerWeek: liftDaysPerWeek,
      recentPaceSecPerKm: recentPace,
      recentRaceTimeSec: recentRaceSec,
      recentRaceDistanceKm: recentRaceKm,
      recentRunDate: raceCandidate?.start.toLocal(),
    );
  }

  static Set<int> _effectiveAvailable(ProgrammeSetup setup, Set<String> warnings) {
    final days = setup.availableWeekdays.where((d) => d >= 1 && d <= 7).toSet();
    if (days.isNotEmpty) return days;
    warnings.add('No available weekdays were selected; using all seven days.');
    return {1, 2, 3, 4, 5, 6, 7};
  }

  static int _planWeeks(
    ProgrammeFamily family,
    ProgrammeSetup setup,
    DateTime start,
    Set<String> warnings,
  ) {
    if (family.isGym) {
      if (setup.eventDate != null) {
        warnings.add('Event date is only used by running/hybrid plans; using the gym block default.');
      }
      return family.defaultWeeks.clamp(family.minWeeks, family.maxWeeks);
    }
    final defaultWeeks = setup.goalType == ProgrammeGoalType.hybrid
        ? 8
        : switch (family.id) {
            'research-3q2l' => family.defaultWeeks,
            _ => switch (setup.runGoal) {
                RunDistanceGoal.generalBase => 8,
                RunDistanceGoal.fiveK || RunDistanceGoal.tenK => 12,
                RunDistanceGoal.halfMarathon => 14,
                RunDistanceGoal.marathon => 16,
              },
          };
    var weeks = defaultWeeks;
    final event = setup.eventDate == null ? null : _day(setup.eventDate!);
    if (event != null) {
      final diff = _daysBetween(start, event);
      if (diff <= 0) {
        warnings.add('Event date is before the start date; using the default plan length.');
      } else {
        final fitted = ((diff + 6) ~/ 7).clamp(family.minWeeks, family.maxWeeks);
        if (fitted != ((diff + 6) ~/ 7)) {
          warnings.add('Event date was fitted to $fitted weeks (safe range ${family.minWeeks}–${family.maxWeeks}).');
        }
        weeks = fitted;
      }
    }
    return weeks.clamp(family.minWeeks, family.maxWeeks);
  }

  static List<_WeekSpec> _gymWeeks(int weeks) {
    final total = math.max(1, weeks);
    if (total <= 2) {
      return [for (var i = 0; i < total; i++) const _WeekSpec('Accumulation')];
    }
    final work = total - 1;
    final accumulation = math.max(1, (work * 0.55).round());
    final intensification = math.max(1, work - accumulation);
    final adjustedAcc = work > accumulation + intensification ? accumulation + (work - accumulation - intensification) : accumulation;
    return [
      for (var i = 0; i < adjustedAcc; i++) const _WeekSpec('Accumulation'),
      for (var i = 0; i < intensification; i++) const _WeekSpec('Intensification'),
      const _WeekSpec('Deload', deload: true, volumeFactor: 0.5),
    ];
  }

  static List<_WeekSpec> _runWeeks(int weeks) {
    final total = math.max(4, weeks);
    final taper = total >= 9 ? 2 : 1;
    final remaining = total - taper;
    final base = (remaining * 0.40).round().clamp(1, remaining - 2);
    final build = (remaining * 0.35).round().clamp(1, remaining - base - 1);
    final peak = remaining - base - build;
    final labels = <String>[
      for (var i = 0; i < base; i++) 'Base',
      for (var i = 0; i < build; i++) 'Build',
      for (var i = 0; i < peak; i++) 'Peak',
      for (var i = 0; i < taper; i++) 'Taper',
    ];
    final baseCount = base;
    final buildCount = build;
    final peakCount = peak;
    final taperCount = taper;
    double factorFor(int index) {
      final phase = labels[index];
      final phaseStart = switch (phase) {
        'Base' => 0,
        'Build' => baseCount,
        'Peak' => baseCount + buildCount,
        _ => baseCount + buildCount + peakCount,
      };
      final phaseCount = switch (phase) {
        'Base' => baseCount,
        'Build' => buildCount,
        'Peak' => peakCount,
        _ => taperCount,
      };
      final pos = index - phaseStart;
      final t = phaseCount <= 1 ? 0.5 : pos / (phaseCount - 1);
      return switch (phase) {
        'Base' => 0.72 + (0.90 - 0.72) * t,
        'Build' => 0.90 + (1.05 - 0.90) * t,
        'Peak' => 1.05 + (1.12 - 1.05) * t,
        _ => taperCount <= 1 ? 0.65 : 0.78 + (0.55 - 0.78) * t,
      };
    }

    final specs = <_WeekSpec>[
      for (var i = 0; i < labels.length; i++)
        _WeekSpec(labels[i], volumeFactor: factorFor(i)),
    ];
    final taperStart = total - taper;
    for (var i = 0; i < specs.length; i++) {
      final weekNumber = i + 1;
      if (i < taperStart && weekNumber % 4 == 0) {
        final phase = specs[i].phase;
        final phaseCount = labels.where((label) => label == phase).length;
        if (phaseCount > 1) {
          specs[i] = const _WeekSpec('Recovery', deload: true, volumeFactor: 0.65);
        }
      }
    }
    return specs;
  }

  static List<int> _pickGymDays(
    ProgramTemplate template,
    Set<int> available,
    Set<int> preferredStrengthDays,
    Set<String> warnings,
  ) {
    final sortedAvailable = available.toList()..sort();
    final count = math.min(template.days.length, sortedAvailable.length);
    if (count < template.days.length) {
      warnings.add('Only ${sortedAvailable.length} available days for a ${template.days.length}-day template; reduced to $count sessions.');
    }
    final used = <int>{};
    final picks = <int>[];
    final preferred = preferredStrengthDays.where(sortedAvailable.contains).toList()..sort();
    for (final day in preferred) {
      if (picks.length >= count) break;
      if (used.add(day)) picks.add(day);
    }
    final templateDays = [for (final day in template.days) if (day.weekday != null) day.weekday!];
    for (final day in templateDays) {
      if (picks.length >= count) break;
      if (sortedAvailable.contains(day) && used.add(day)) picks.add(day);
    }
    for (final day in sortedAvailable) {
      if (picks.length >= count) break;
      if (used.add(day)) picks.add(day);
    }
    if (preferredStrengthDays.any((day) => !available.contains(day))) {
      warnings.add('Some preferred strength days were unavailable and were replaced.');
    }
    return picks;
  }

  static _RunSchedule _scheduleRunPlan({
    required ProgrammeSetup setup,
    required ProgrammeFamily family,
    required Set<int> available,
    required Set<String> warnings,
  }) {
    int runDays;
    int qualityCount;
    int strengthDays;
    final runGoal = setup.runGoal;
    if (family.id == 'research-3q2l') {
      runDays = 3;
      qualityCount = 2;
      strengthDays =
          setup.goalType == ProgrammeGoalType.hybrid || setup.maintenanceLifts ? 2 : 0;
    } else {
      runDays = _runDaysFor(level: setup.level, goal: runGoal);
      if (family.id == 'research-2q') {
        qualityCount = 2;
      } else if (runGoal == RunDistanceGoal.generalBase || setup.level == ProgrammeLevel.beginner) {
        qualityCount = 1;
      } else {
        qualityCount = 2;
      }
      if (setup.goalType == ProgrammeGoalType.hybrid) {
        strengthDays = family.id == 'research-2q'
            ? (setup.level == ProgrammeLevel.advanced ? 2 : 1)
            : 2;
      } else if (family.id == 'research-80-20') {
        // Mandatory for this family: its catalogue/wizard copy promises
        // maintenance lifts as programme contents, not an opt-in — users
        // who pick 80/20 get strength sessions (subject to day clamps).
        strengthDays = 2;
      } else if (setup.maintenanceLifts) {
        // Running goal with the wizard's maintenance-lifts opt-in (default
        // on for research-80-20, whose catalogue copy promises up to two
        // maintenance strength days): subject to the available-days
        // clamps below, which warn when they reduce it.
        strengthDays = 2;
      } else {
        strengthDays = 0;
      }
    }
    runDays = runDays.clamp(1, 6);
    qualityCount = qualityCount.clamp(0, math.min(3, runDays - 1));
    var requested = runDays + strengthDays;
    if (requested > available.length) {
      final reducedStrength = math.max(0, strengthDays - (requested - available.length));
      if (reducedStrength != strengthDays) {
        warnings.add('Limited available days reduced strength sessions from $strengthDays to $reducedStrength.');
      }
      strengthDays = reducedStrength;
    }
    final longRole = const _RunRole('long', _RunKind.longRun);
    List<_RunRole> qualityRoles;
    if (family.id == 'research-3q2l') {
      qualityRoles = const [
        _RunRole('interval', _RunKind.vo2max),
        _RunRole('tempo', _RunKind.threshold),
      ];
    } else if (family.id == 'research-2q') {
      qualityRoles = [
        const _RunRole('tempo', _RunKind.threshold),
        _RunRole(
          'quality',
          (runGoal == RunDistanceGoal.halfMarathon || runGoal == RunDistanceGoal.marathon)
              ? _RunKind.marathonPace
              : _RunKind.vo2max,
        ),
      ];
    } else {
      qualityRoles = [
        const _RunRole('tempo', _RunKind.threshold),
        if (qualityCount >= 2)
          _RunRole(
            'quality',
            (runGoal == RunDistanceGoal.halfMarathon || runGoal == RunDistanceGoal.marathon)
                ? _RunKind.marathonPace
                : _RunKind.vo2max,
          ),
      ];
    }
    if (qualityRoles.length > qualityCount) {
      qualityRoles = qualityRoles.sublist(0, qualityCount);
    }
    // Generate up to the requested quality count (research families).
    if (family.id == 'research-80-20' && qualityCount >= 2 && qualityRoles.length < 2) {
      qualityRoles = [
        ...qualityRoles,
        _RunRole(
          'quality',
          (runGoal == RunDistanceGoal.halfMarathon || runGoal == RunDistanceGoal.marathon)
              ? _RunKind.marathonPace
              : _RunKind.vo2max,
        ),
      ];
    }
    var easyCount = math.max(0, runDays - 1 - qualityRoles.length);
    var roles = <_RunRole>[longRole, ...qualityRoles, for (var i = 0; i < easyCount; i++) _RunRole('easy${i + 1}', _RunKind.easy)];
    if (roles.length > available.length) {
      final trimmed = roles.length - available.length;
      if (trimmed > 0) {
        warnings.add('Limited available days reduced the running sessions by $trimmed.');
        roles = roles.sublist(0, math.max(1, available.length));
      }
    }
    // Keep quality and long before easy roles if we had to trim.
    if (roles.length > 1 + qualityRoles.length) {
      easyCount = roles.length - 1 - qualityRoles.length;
    } else {
      easyCount = math.max(0, roles.length - 1 - qualityRoles.length);
      if (roles.length < 1 + qualityRoles.length) {
        qualityRoles = roles.sublist(1);
      }
    }
    if (strengthDays > math.max(0, available.length - roles.length)) {
      final reduced = math.max(0, available.length - roles.length);
      if (reduced != strengthDays) {
        warnings.add('Limited available days reduced strength sessions to $reduced.');
      }
      strengthDays = reduced;
    }

    final longDay = _pickLongDay(setup, available, warnings);
    final fixedStrength = <int>[];
    final prefStrength = setup.preferredStrengthDays.where(available.contains).toList()..sort();
    for (final day in prefStrength) {
      if (fixedStrength.length >= strengthDays) break;
      if (day == longDay) continue;
      if (!fixedStrength.contains(day)) fixedStrength.add(day);
    }
    if (setup.preferredStrengthDays.any((day) => !available.contains(day))) {
      warnings.add('Some preferred strength days were unavailable and were replaced.');
    }
    final used = <int>{longDay, ...fixedStrength};
    final qualityOrder = const [2, 4, 3, 5, 1, 6, 7];
    final qualityDays = <int>[];
    for (var i = 0; i < qualityRoles.length; i++) {
      final candidates = available.where((day) => !used.contains(day)).toList();
      if (candidates.isEmpty) break;
      var good = candidates
          .where((day) =>
              !fixedStrength.contains(_prevDay(day)) && !qualityDays.any((pick) => _adjacent(day, pick)))
          .toList();
      if (good.isEmpty) {
        good = candidates.where((day) => !fixedStrength.contains(_prevDay(day))).toList();
      }
      final pool = good.isNotEmpty ? good : candidates;
      pool.sort((a, b) => _prefIndex(a, qualityOrder).compareTo(_prefIndex(b, qualityOrder)));
      final pick = pool.first;
      qualityDays.add(pick);
      used.add(pick);
    }
    final easyDays = <int>[];
    final easyOrder = const [3, 5, 1, 2, 4, 6, 7];
    for (var i = 0; i < easyCount; i++) {
      final candidates = available.where((day) => !used.contains(day)).toList();
      if (candidates.isEmpty) break;
      candidates.sort((a, b) => _prefIndex(a, easyOrder).compareTo(_prefIndex(b, easyOrder)));
      final pick = candidates.first;
      easyDays.add(pick);
      used.add(pick);
    }
    final keyDays = <int>{longDay, ...qualityDays};
    final strengthList = [...fixedStrength];
    final strengthOrder = const [1, 3, 5, 2, 4, 6, 7];
    while (strengthList.length < strengthDays) {
      final candidates = available.where((day) => !used.contains(day)).toList();
      if (candidates.isEmpty) break;
      var safe = candidates.where((day) => !keyDays.contains(_nextDay(day))).toList();
      if (safe.isEmpty) safe = candidates;
      safe.sort((a, b) => _prefIndex(a, strengthOrder).compareTo(_prefIndex(b, strengthOrder)));
      final pick = safe.first;
      strengthList.add(pick);
      used.add(pick);
    }
    for (final day in strengthList) {
      final next = _nextDay(day);
      if (keyDays.contains(next)) {
        warnings.add(
            'Strength on ${_weekdayName(day)} sits immediately before a key run or long run on ${_weekdayName(next)}; consider moving it.');
      }
    }
    final runAssignments = <(_RunRole, int)>[
      (longRole, longDay),
      for (var i = 0; i < qualityRoles.length && i < qualityDays.length; i++)
        (qualityRoles[i], qualityDays[i]),
      for (var i = 0; i < easyCount && i < easyDays.length; i++)
        (_RunRole('easy${i + 1}', _RunKind.easy), easyDays[i]),
    ];
    final easyRolesFinal = [for (final a in runAssignments) if (a.$1.kind == _RunKind.easy) a.$1];
    return _RunSchedule(
      runRoles: [for (final a in runAssignments) a.$1],
      qualityRoles: qualityRoles,
      easyRoles: easyRolesFinal,
      runAssignments: runAssignments,
      strengthDays: strengthList,
    );
  }

  static int _runDaysFor({required ProgrammeLevel level, required RunDistanceGoal goal}) {
    if (goal == RunDistanceGoal.marathon) {
      return switch (level) {
        ProgrammeLevel.beginner => 4,
        ProgrammeLevel.intermediate => 5,
        ProgrammeLevel.advanced => 6,
      };
    }
    return switch (level) {
      ProgrammeLevel.beginner => 3,
      ProgrammeLevel.intermediate => 4,
      ProgrammeLevel.advanced => 5,
    };
  }

  static int _pickLongDay(ProgrammeSetup setup, Set<int> available, Set<String> warnings) {
    final preferred = setup.preferredLongDay;
    if (preferred != null && available.contains(preferred)) return preferred;
    if (preferred != null) {
      warnings.add('Preferred long-run day was unavailable; using another available day.');
    }
    for (final day in const [6, 7, 5, 4, 3, 2, 1]) {
      if (available.contains(day)) return day;
    }
    return available.first;
  }

  static Map<String, double> _runShares(
    ProgrammeFamily family,
    List<_RunRole> roles,
    List<_RunRole> qualityRoles,
    List<_RunRole> easyRoles, {
    RunDistanceGoal runGoal = RunDistanceGoal.generalBase,
  }) {
    final shares = <String, double>{};
    final long = roles.where((role) => role.kind == _RunKind.longRun).first;
    // Marathon long runs carry a larger share so peak long duration reaches
    // goal scale under the ramped base (40% vs the usual 35%).
    final longShare = runGoal == RunDistanceGoal.marathon ? 0.40 : 0.35;
    if (easyRoles.isEmpty) {
      if (qualityRoles.isEmpty) {
        shares[long.key] = 1;
      } else {
        shares[long.key] = longShare == 0.35 ? 0.36 : longShare;
        final remaining = 1 - shares[long.key]!;
        for (final role in qualityRoles) {
          shares[role.key] = remaining / qualityRoles.length;
        }
      }
      return shares;
    }
    shares[long.key] = longShare;
    final qualityShare = family.id == 'research-2q' ? 0.40 : 0.30;
    if (qualityRoles.isEmpty) {
      final easyShare = 1 - longShare;
      for (var i = 0; i < easyRoles.length; i++) {
        shares[easyRoles[i].key] = easyShare / easyRoles.length;
      }
    } else {
      for (final role in qualityRoles) {
        shares[role.key] = qualityShare / qualityRoles.length;
      }
      final easyShare = 1 - longShare - qualityShare;
      for (final role in easyRoles) {
        shares[role.key] = easyShare / easyRoles.length;
      }
    }
    return shares;
  }

  /// Goal-table weekly km for the setup's level (the ramp target), with the
  /// research-3q2l family discount applied.
  static double _goalTableKm(ProgrammeSetup setup, ProgrammeFamily family) {
    final table = switch (setup.runGoal) {
      RunDistanceGoal.generalBase => const [15.0, 25.0, 35.0],
      RunDistanceGoal.fiveK => const [18.0, 28.0, 40.0],
      RunDistanceGoal.tenK => const [22.0, 35.0, 48.0],
      RunDistanceGoal.halfMarathon => const [30.0, 48.0, 65.0],
      RunDistanceGoal.marathon => const [40.0, 60.0, 80.0],
    }[setup.level.index];
    return family.id == 'research-3q2l' ? table * 0.9 : table;
  }

  /// Conservative starting base: current fitness clamped to 0.6–1.2× the
  /// goal table (or the table itself with no fitness history).
  static double _baseWeeklyKm(ProgrammeSetup setup, ProgrammeFamily family) {
    final table = _goalTableKm(setup, family);
    var base = table;
    if (setup.currentWeeklyRunKm > 0) {
      base = setup.currentWeeklyRunKm.clamp(table * 0.6, table * 1.2).toDouble();
    }
    return math.max(8, base);
  }

  static int _paceSec(_RunKind kind, ProgrammeSetup setup) {
    final base = switch (kind) {
      _RunKind.easy => 390,
      _RunKind.recovery => 420,
      _RunKind.threshold => 300,
      _RunKind.vo2max => 270,
      _RunKind.marathonPace => 300,
      _RunKind.longRun => 380,
    };
    final reference = setup.recentPaceSecPerKm;
    if (reference == null || reference <= 0) return base;
    final scale = (reference / 300).clamp(0.75, 1.3);
    return (base * scale).round();
  }

  static String _runKindKey(_RunKind kind) => switch (kind) {
        _RunKind.easy => 'easy',
        _RunKind.recovery => 'recovery',
        _RunKind.longRun => 'long',
        _RunKind.threshold => 'threshold',
        _RunKind.vo2max => 'vo2max',
        _RunKind.marathonPace => 'mp',
      };

  static IntervalTemplate _runTemplate({
    required String id,
    required _RunRole role,
    required int minutes,
    required String phase,
    required String programmeName,
  }) {
    final seconds = math.max(600, minutes * 60);
    final blocks = <IntervalBlock>[];
    late final String name;
    late final RunSessionPurpose purpose;
    late final String notes;
    switch (role.kind) {
      case _RunKind.easy:
        purpose = RunSessionPurpose.easy;
        name = 'Easy run $minutes min';
        notes = 'Conversational aerobic effort. Stay relaxed and in control.';
        blocks.add(IntervalBlock(steps: [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: seconds,
            zone: 2,
            target: const StepTarget(racePace: RacePace.easy),
          ),
        ]));
      case _RunKind.recovery:
        purpose = RunSessionPurpose.recovery;
        name = 'Recovery run $minutes min';
        notes = 'Very easy recovery effort; keep it light.';
        blocks.add(IntervalBlock(steps: [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: seconds,
            zone: 1,
            target: const StepTarget(racePace: RacePace.easy),
          ),
        ]));
      case _RunKind.longRun:
        purpose = RunSessionPurpose.longRun;
        name = 'Long run $minutes min';
        notes = 'Steady conversational effort; finish with a relaxed last few minutes.';
        blocks.add(IntervalBlock(steps: [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: seconds,
            zone: 2,
            target: const StepTarget(racePace: RacePace.easy),
          ),
        ]));
      case _RunKind.threshold:
        purpose = RunSessionPurpose.threshold;
        final workMin = math.max(10, minutes - 20);
        name = 'Tempo $workMin min';
        notes = 'Comfortably hard and even; keep the final minutes controlled.';
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.warmup, seconds: 600, zone: 2),
        ]));
        blocks.add(IntervalBlock(steps: [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: workMin * 60,
            zone: 4,
            target: const StepTarget(racePace: RacePace.threshold),
          ),
        ]));
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.cooldown, seconds: 600),
        ]));
      case _RunKind.vo2max:
        purpose = RunSessionPurpose.vo2max;
        final reps = math.max(3, math.min(6, ((minutes - 20) / 6).floor()));
        name = 'VO₂ intervals $reps × 4 min';
        notes = 'Hard but controlled repetitions with easy jog recovery.';
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.warmup, seconds: 600, zone: 2),
        ]));
        blocks.add(IntervalBlock(repeat: reps, steps: const [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: 240,
            zone: 5,
            target: StepTarget(racePace: RacePace.interval),
          ),
          IntervalStep(kind: IntervalKind.recover, seconds: 120, zone: 2),
        ]));
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.cooldown, seconds: 600),
        ]));
      case _RunKind.marathonPace:
        purpose = RunSessionPurpose.marathonPace;
        final reps = math.max(1, math.min(3, ((minutes - 20) / 25).floor()));
        name = 'Marathon pace $reps × 10 min';
        notes = 'Practise goal marathon pace with controlled recoveries.';
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.warmup, seconds: 600, zone: 2),
        ]));
        blocks.add(IntervalBlock(repeat: reps, steps: const [
          IntervalStep(
            kind: IntervalKind.work,
            seconds: 600,
            zone: 4,
            target: StepTarget(racePace: RacePace.mp),
          ),
          IntervalStep(kind: IntervalKind.recover, seconds: 120, zone: 2),
        ]));
        blocks.add(IntervalBlock(steps: const [
          IntervalStep(kind: IntervalKind.cooldown, seconds: 600),
        ]));
    }
    return IntervalTemplate(
      id: id,
      name: name,
      sport: 'run',
      purpose: purpose,
      notes: notes,
      source: '$programmeName · ${phase.isEmpty ? 'Plan' : phase}',
      licence: 'Original Soleus-generated structure',
      blocks: blocks,
    );
  }

  static Routine _strengthRoutine({
    required String id,
    required String name,
    required String group,
    required List<(Exercise, int)> exercises,
    required int reps,
    String Function(String id)? modeOf,
  }) {
    final ids = <String>[];
    final sets = <String, int>{};
    final plan = <String, List<PlannedSet>>{};
    for (final (exercise, setCount) in exercises) {
      if (ids.contains(exercise.id)) continue;
      ids.add(exercise.id);
      sets[exercise.id] = setCount;
      final timed = modeOf?.call(exercise.id) == 'time';
      plan[exercise.id] = [
        for (var i = 0; i < setCount; i++)
          timed ? const PlannedSet(sec: 40) : PlannedSet(reps: reps),
      ];
    }
    return Routine(
      id,
      name,
      ids,
      sets: sets,
      plan: plan,
      group: group,
    );
  }

  static List<List<(String, int)>> _maintenanceExercises() {
    // Two original maintenance strength templates built from the existing
    // runner-sessions strength pack; names are resolved/substituted by book.
    return const <List<(String, int)>>[
      <(String, int)>[
        ('Barbell Romanian Deadlift', 3),
        ('Front-Foot Elevated Split Squat', 3),
        ('Hip Thrust', 3),
        ('Barbell Standing Calf Raise', 3),
        ('Plank', 3),
      ],
      <(String, int)>[
        ('Bodyweight Drop Jump Squat', 3),
        ('Dumbbell Step-up', 3),
        ('Dumbbell Romanian Deadlift', 3),
        ('Side Plank Hip Adduction', 3),
        ('Dead Bug', 3),
      ],
    ];
  }

  static int _levelSets(int base, ProgrammeLevel level) {
    final value = math.max(1, base);
    return switch (level) {
      ProgrammeLevel.beginner => value <= 1 ? value : math.max(2, value - 1),
      ProgrammeLevel.intermediate => value,
      ProgrammeLevel.advanced => math.min(6, value + 1),
    };
  }

  static int _phaseStrengthSets(int base, String phase) => switch (phase) {
        'Deload' || 'Recovery' => math.max(1, (base * 0.5).ceil()),
        'Taper' => math.max(1, (base * 0.6).ceil()),
        _ => base,
      };

  static int _strengthReps(ProgrammeLevel level, String phase) {
    final accumulation = phase == 'Accumulation' || phase == 'Base';
    if (accumulation) {
      return switch (level) {
        ProgrammeLevel.beginner => 10,
        ProgrammeLevel.intermediate => 8,
        ProgrammeLevel.advanced => 6,
      };
    }
    return switch (level) {
      ProgrammeLevel.beginner => 8,
      ProgrammeLevel.intermediate => 6,
      ProgrammeLevel.advanced => 5,
    };
  }

  static int _strengthMinutes(List<(Exercise, int)> exercises) {
    final sets = exercises.fold<int>(0, (sum, entry) => sum + entry.$2);
    final minutes = (exercises.length * 2.5 + sets * 2.2).round();
    return minutes.clamp(15, 180);
  }

  static String _setupKey(ProgrammeSetup setup, String familyId, DateTime start, int weeks) {
    final weekdays = setup.availableWeekdays.toList()..sort();
    final strengthDays = setup.preferredStrengthDays.toList()..sort();
    return [
      familyId,
      setup.goalType.name,
      setup.runGoal.name,
      setup.level.name,
      setup.eventDate == null ? '' : _dayString(_day(setup.eventDate!)),
      setup.equipment.name,
      _dayString(start),
      '$weeks',
      weekdays.join(','),
      '${setup.preferredLongDay ?? ''}',
      strengthDays.join(','),
      '${setup.maxSessionMinutes}',
      setup.recentRaceTimeSec ?? '',
      setup.recentRaceDistanceKm ?? '',
      setup.currentWeeklyRunKm,
      setup.currentRunDaysPerWeek,
      setup.currentLiftDaysPerWeek,
    ].join('|');
  }

  static String _stableHash(String text) {
    var hash = 0x811c9dc5;
    for (final code in text.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(36);
  }

  static String _slug(String text) {
    final slug = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'x' : slug;
  }

  static DateTime _day(DateTime day) => DateTime(day.year, day.month, day.day);

  static String _dayString(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  static int _daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static int _nextDay(int weekday) => weekday >= 7 ? 1 : weekday + 1;
  static int _prevDay(int weekday) => weekday <= 1 ? 7 : weekday - 1;

  static bool _adjacent(int a, int b) {
    final diff = (a - b).abs();
    return diff == 1 || diff == 6;
  }

  static int _prefIndex(int day, List<int> order) {
    final index = order.indexOf(day);
    return index < 0 ? 99 : index;
  }

  static String _weekdayName(int weekday) => t.weekday(weekday);
}

class _RunSchedule {
  const _RunSchedule({
    required this.runRoles,
    required this.qualityRoles,
    required this.easyRoles,
    required this.runAssignments,
    required this.strengthDays,
  });

  final List<_RunRole> runRoles;
  final List<_RunRole> qualityRoles;
  final List<_RunRole> easyRoles;
  final List<(_RunRole, int)> runAssignments;
  final List<int> strengthDays;
}
