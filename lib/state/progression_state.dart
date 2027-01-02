part of 'fit_state.dart';

mixin AdaptiveFlags on FitCore {
  bool adaptiveOn = false;
  final Set<String> adaptiveOptOut = {};
  final Map<String, int> adaptivePhase = {};

  bool adaptiveFor(String exerciseId) => adaptiveOn && !adaptiveOptOut.contains(exerciseId);

  void setAdaptive(bool on) {
    adaptiveOn = on;
    _persist();
    notifyListeners();
  }

  void toggleAdaptiveOptOut(String exerciseId) {
    if (!adaptiveOptOut.remove(exerciseId)) adaptiveOptOut.add(exerciseId);
    _persist();
    notifyListeners();
  }
}

mixin ProgressionState
    on FitCore, LibraryState, SettingsState, RoutinesState, AdaptiveFlags, TrainingProfile, ProgrammeState {
  /// The routine exercises the engine can advance: the lift-mode ones the
  /// routines plan, named and sorted for the opt-out list.
  List<String> get adaptiveCandidates {
    final ids = <String>{};
    for (final r in routines) {
      for (final id in r.exerciseIds) {
        if (modeOf(id).isNotEmpty) continue;
        if (exerciseById(id) == null) continue;
        ids.add(id);
      }
    }
    return ids.toList()..sort((a, b) {
      String name(String id) => t.catalogName(id, exerciseById(id)!.name);
      return name(a).toLowerCase().compareTo(name(b).toLowerCase());
    });
  }

  /// How many of the candidates the user has opted out of.
  int get adaptiveOptOutCount => adaptiveCandidates.where(adaptiveOptOut.contains).length;

  double? runBlockStartKm;
  int runBlockWeek = 1;
  String? runBlockWeekKey;
  bool runGoalAsked = false;
  DateTime? injuryFrom;

  InjuryBackOff? get injury => injuryFrom == null ? null : InjuryBackOff(startDay: injuryFrom!);

  bool get injuryActive => injury?.activeOn(DateTime.now()) ?? false;

  double injuryScaleOn(DateTime day) => injury?.scaleOn(day) ?? 1;

  double _injuryScaleForWeek(DateTime weekStart, DateTime today) {
    final day = _dayKey(today);
    final start = _dayKey(weekStart);
    final effective = !day.isBefore(start) && day.isBefore(start.add(const Duration(days: 7))) ? day : start;
    return injuryScaleOn(effective);
  }

  void flagInjury({DateTime? now}) {
    injuryFrom = _dayKey(now ?? DateTime.now());
    _persist();
    notifyListeners();
  }

  void clearInjury({DateTime? on}) {
    if (injuryFrom == null) return;
    if (on != null && injuryFrom != _dayKey(on)) return;
    injuryFrom = null;
    _persist();
    notifyListeners();
  }

  RunningBlock? get runningBlock {
    final start = runBlockStartKm;
    if (start == null || start <= 0) return null;
    return RunningBlock(startKm: start, week: runBlockWeek.clamp(1, RunningBlock.span));
  }

  /// True when the active programme owns running volume, so the legacy
  /// four-week Running block is suppressed for that user.
  bool get activeProgrammeRuns {
    final programme = activeProgramme;
    if (programme == null) return false;
    for (final week in programme.weeks) {
      if (week.targetKm != null) return true;
      for (final slots in week.days.values) {
        if (slots.any((slot) => slot.isRun)) return true;
      }
    }
    return false;
  }

  bool get hasRunningGoal =>
      adaptiveOn && trainsDistance && runningBlock != null && !activeProgrammeRuns;

  ({Programme programme, int weekIndex})? _activeRunWeek({DateTime? now}) {
    final programme = activeProgramme;
    if (programme == null || programme.weeks.isEmpty) return null;
    final day = now ?? DateTime.now();
    final start = programme.startDate;
    if (start == null) return (programme: programme, weekIndex: 0);
    final diff = daysBetween(start, day);
    if (diff < 0) return null;
    final index = diff ~/ 7;
    if (index >= programme.weeks.length) return null;
    return (programme: programme, weekIndex: index);
  }

  double? programmeWeekTargetKm(Programme programme, int weekIndex, {DateTime? now}) {
    if (weekIndex < 0 || weekIndex >= programme.weeks.length) return null;
    final base = programme.weeks[weekIndex].targetKm;
    if (base == null) return null;
    final scale = adaptiveOn
        ? ((programmeAdaptive[programme.id]?['scale'] as num?)?.toDouble() ?? 1.0)
        : 1.0;
    final start = programme.startDate;
    final weekStart = start == null ? _dayKey(now ?? DateTime.now()) : _dayKey(start).add(Duration(days: weekIndex * 7));
    final injuryScale = _injuryScaleForWeek(weekStart, now ?? DateTime.now());
    return ((base * scale * injuryScale) * 10).round() / 10;
  }

  double? activeProgrammeRunTargetKm({DateTime? now}) {
    final current = _activeRunWeek(now: now);
    if (current == null) return null;
    return programmeWeekTargetKm(current.programme, current.weekIndex, now: now);
  }

  double? activeProgrammeRunNextKm({DateTime? now}) {
    final current = _activeRunWeek(now: now);
    if (current == null) return null;
    final target = programmeWeekTargetKm(current.programme, current.weekIndex, now: now);
    if (target == null) return null;
    return programmeWeekTargetKm(current.programme, current.weekIndex + 1, now: now) ?? target;
  }

  int? activeProgrammeRunWeekNumber({DateTime? now}) {
    final current = _activeRunWeek(now: now);
    if (current == null) return null;
    return current.weekIndex + 1;
  }

  double activeProgrammeRunDoneKm({DateTime? now}) {
    final current = _activeRunWeek(now: now);
    if (current == null) return 0;
    final programme = current.programme;
    final start = programme.startDate;
    final nowDay = _dayKey(now ?? DateTime.now());
    final from = start == null
        ? _runWeekStart(nowDay)
        : start.add(Duration(days: current.weekIndex * 7));
    final normalized = _dayKey(from);
    return _runKmBetween(normalized, normalized.add(const Duration(days: 7)));
  }

  bool get hasProgrammeRunGoal => activeProgrammeRunTargetKm() != null;

  static bool _isVolumeOverridePhase(String phase) {
    final value = phase.trim().toLowerCase();
    return value == 'recovery' || value == 'deload' || value == 'taper';
  }

  /// Evaluates completed programme weeks against their adaptive run-volume
  /// targets. A met week keeps/raises the adaptive scale; a missed week scales
  /// future normal weeks back. Recovery/deload/taper weeks keep their planned
  /// reduced target and never change the scale.
  void syncProgrammeRunningAdaptive({DateTime? now}) {
    if (!adaptiveOn || !trainsDistance) return;
    final programme = activeProgramme;
    if (programme == null || programme.weeks.isEmpty) return;
    final start = programme.startDate;
    if (start == null) return;
    final today = _dayKey(now ?? DateTime.now());
    final completed = daysBetween(start, today) ~/ 7;
    if (completed <= 0) return;
    final rawState = programmeAdaptive[programme.id] ?? const <String, dynamic>{};
    final state = Map<String, dynamic>.from(rawState);
    var scale = (state['scale'] as num?)?.toDouble() ?? 1.0;
    var evaluatedThrough = (state['evaluatedThrough'] as num?)?.toInt() ?? -1;
    final history = <String, dynamic>{
      for (final entry in ((state['history'] as Map?) ?? const {}).entries)
        entry.key.toString(): Map<String, dynamic>.from(entry.value as Map),
    };
    var changed = false;
    final lastWeek = completed > programme.weeks.length ? programme.weeks.length : completed;
    for (var weekIndex = evaluatedThrough + 1; weekIndex < lastWeek; weekIndex++) {
      final week = programme.weeks[weekIndex];
      final generated = week.targetKm;
      if (generated == null) {
        evaluatedThrough = weekIndex;
        changed = true;
        continue;
      }
      final from = _dayKey(start).add(Duration(days: weekIndex * 7));
      final effective = ((generated * scale * injuryScaleOn(from)) * 10).round() / 10;
      final actual = _runKmBetween(from, from.add(const Duration(days: 7)));
      final met = actual + 0.05 >= effective;
      final overridePhase = _isVolumeOverridePhase(week.phase);
      var adjusted = false;
      if (!overridePhase) {
        final before = scale;
        if (met) {
          scale = (scale * 1.05).clamp(0.5, 1.0).toDouble();
        } else {
          scale = (scale * 0.9).clamp(0.5, 1.0).toDouble();
        }
        adjusted = (scale - before).abs() > 0.0005;
      }
      history['$weekIndex'] = {
        'phase': week.phase,
        'target': effective,
        'actual': (actual * 10).round() / 10,
        'met': met,
        'adjusted': adjusted,
        'scale': ((scale * 1000).round() / 1000),
      };
      evaluatedThrough = weekIndex;
      changed = true;
    }
    if (!changed) return;
    state['scale'] = ((scale * 1000).round() / 1000);
    state['evaluatedThrough'] = evaluatedThrough;
    state['history'] = history;
    programmeAdaptive[programme.id] = state;
    _persist();
    notifyListeners();
  }

  /// Latest run week whose completed/missed result actually changed the
  /// programme's adaptive scale. Returns a 1-based week number.
  ({int week, bool met})? latestProgrammeRunAdaptation(String programmeId) {
    final state = programmeAdaptive[programmeId];
    if (state == null) return null;
    final history = state['history'];
    if (history is! Map) return null;
    ({int week, bool met})? latest;
    for (final entry in history.entries) {
      if (entry.value is! Map) continue;
      final weekIndex = int.tryParse(entry.key.toString());
      if (weekIndex == null) continue;
      final map = entry.value as Map;
      final phase = map['phase']?.toString() ?? '';
      final storedAdjusted = map['adjusted'];
      final adjusted = storedAdjusted is bool
          ? storedAdjusted
          : _isVolumeOverridePhase(phase)
              ? false
              : map['met'] == false;
      if (!adjusted) continue;
      final candidate = (week: weekIndex + 1, met: map['met'] == true);
      if (latest == null || candidate.week >= latest.week) latest = candidate;
    }
    return latest;
  }

  /// 1-based week of the last lift target propagation inside a programme.
  int? latestProgrammeLiftAdaptationWeek(String programmeId) {
    final raw = programmeAdaptive[programmeId]?['liftAdjusted'];
    if (raw is! Map) return null;
    final week = (raw['week'] as num?)?.toInt();
    if (week == null || week <= 0) return null;
    return week;
  }

  /// Updates future non-manual strength slot targets in a programme after the
  /// existing adaptive lifting rule has advanced the routine default.
  void propagateAdaptiveLiftToProgramme(ProgrammeSlotRef? ref, LoggedSession entry) {
    if (ref == null || !adaptiveOn || !trainsLift) return;
    final routineId = entry.routineId;
    if (routineId == null) return;
    final routine = routineById(routineId);
    final programme = programmeById(ref.programmeId);
    if (routine == null || programme == null) return;
    final updated = <String, List<PlannedSet>>{};
    for (final exercise in entry.exercises) {
      if (!adaptiveFor(exercise.id) || !routine.exerciseIds.contains(exercise.id)) continue;
      final mode = modeOf(exercise.id);
      if (mode == 'cardio' || mode == 'time') continue;
      final planned = routine.plan[exercise.id];
      if (planned == null || planned.isEmpty) continue;
      updated[exercise.id] = [...planned];
    }
    if (updated.isEmpty) return;
    var changed = false;
    final weeks = <ProgrammeWeek>[];
    for (var weekIndex = 0; weekIndex < programme.weeks.length; weekIndex++) {
      final week = programme.weeks[weekIndex];
      final days = <int, List<ProgrammeSlot>>{};
      for (final dayEntry in week.days.entries) {
        final weekday = dayEntry.key;
        final slots = <ProgrammeSlot>[];
        for (var slotIndex = 0; slotIndex < dayEntry.value.length; slotIndex++) {
          final slot = dayEntry.value[slotIndex];
          final isFuture = weekIndex > ref.weekIndex ||
              (weekIndex == ref.weekIndex &&
                  (weekday > ref.weekday || (weekday == ref.weekday && slotIndex > ref.slotIndex)));
          if (!isFuture || !slot.isStrength) {
            slots.add(slot);
            continue;
          }
          final slotRoutine = routineById(slot.routineId!);
          final overrides = <String, List<PlannedSet>>{
            for (final entry in slot.plannedOverrides.entries) entry.key: [...entry.value],
          };
          final manual = {...slot.manualTargets};
          var slotChanged = false;
          for (final target in updated.entries) {
            final exerciseId = target.key;
            final relevant =
                (slotRoutine?.exerciseIds.contains(exerciseId) ?? false) || overrides.containsKey(exerciseId);
            if (!relevant || manual.contains(exerciseId)) continue;
            if (_samePlanned(overrides[exerciseId], target.value)) continue;
            overrides[exerciseId] = [...target.value];
            slotChanged = true;
          }
          if (slotChanged) {
            slots.add(slot.copyWith(plannedOverrides: overrides));
            changed = true;
          } else {
            slots.add(slot);
          }
        }
        days[weekday] = slots;
      }
      weeks.add(week.copyWith(days: days));
    }
    if (!changed) return;
    final index = programmes.indexWhere((item) => item.id == programme.id);
    if (index < 0) return;
    programmes[index] = programme.copyWith(weeks: weeks);
    final priorState = programmeAdaptive[programme.id] ?? const <String, dynamic>{};
    final nextState = Map<String, dynamic>.from(priorState);
    nextState['liftAdjusted'] = {
      'week': ref.weekIndex + 1,
      'exercises': updated.length,
      'at': DateTime.now().toIso8601String(),
    };
    programmeAdaptive[programme.id] = nextState;
    _persist();
    notifyListeners();
  }

  bool _samePlanned(List<PlannedSet>? a, List<PlannedSet> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x.reps != y.reps ||
          x.kind != y.kind ||
          x.sec != y.sec ||
          x.km != y.km ||
          ((x.weightKg ?? 0) - (y.weightKg ?? 0)).abs() > 0.0005) {
        return false;
      }
    }
    return true;
  }

  double? get weeklyRunTargetKm {
    if (!hasRunningGoal) return null;
    final target = runningBlock!.targetKm * injuryScaleOn(DateTime.now());
    return (target * 10).round() / 10;
  }

  double? get weeklyRunNextKm {
    final block = runningBlock;
    if (!hasRunningGoal || block == null) return null;
    final next = block.after(block.targetKm);
    final target = (next?.targetKm ?? block.targetKm) * injuryScaleOn(DateTime.now().add(const Duration(days: 7)));
    return (target * 10).round() / 10;
  }

  DateTime _runWeekStart(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return d.subtract(Duration(days: (d.weekday - weekStartDay + 7) % 7));
  }

  String _runKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  double _runKmBetween(DateTime from, DateTime to) {
    final m = SummaryMetrics.of(
        TrainingLog.instance.activitiesInRange(from, to).where((e) => e.kind == ActivityKind.cardio));
    return (m[ActivityMetric.distance] ?? 0).toDouble() / 1000;
  }

  double get weeklyRunDoneKm {
    final start = _runWeekStart(DateTime.now());
    return _runKmBetween(start, start.add(const Duration(days: 7)));
  }

  void markRunGoalAsked() {
    if (runGoalAsked) return;
    runGoalAsked = true;
    _persist();
    notifyListeners();
  }

  void setWeeklyRunTarget(double km, {DateTime? now}) {
    final rounded = (km * 10).round() / 10;
    if (rounded < 1) return;
    runGoalAsked = true;
    runBlockStartKm = rounded;
    runBlockWeek = 1;
    runBlockWeekKey = _runKey(_runWeekStart(now ?? DateTime.now()));
    _persist();
    notifyListeners();
  }

  void clearWeeklyRunTarget() {
    runBlockStartKm = null;
    runBlockWeek = 1;
    runBlockWeekKey = null;
    runGoalAsked = false;
    _persist();
    notifyListeners();
  }

  void syncRunningBlock({DateTime? now}) {
    syncProgrammeRunningAdaptive(now: now);
    final start = runBlockStartKm;
    final stored = runBlockWeekKey;
    if (start == null || start <= 0 || stored == null) return;
    final cur = _runWeekStart(now ?? DateTime.now());
    final parts = stored.split('-').map(int.tryParse).toList();
    if (parts.length != 3 || parts.any((x) => x == null)) {
      runBlockWeekKey = _runKey(cur);
      _persist();
      return;
    }
    var key = DateTime(parts[0]!, parts[1]!, parts[2]!);
    if (!key.isBefore(cur)) return;
    var block = RunningBlock(startKm: start, week: runBlockWeek.clamp(1, RunningBlock.span));
    while (key.isBefore(cur)) {
      final next = key.add(const Duration(days: 7));
      final km = _runKmBetween(key, next);
      final scale = injuryScaleOn(key);
      block = block.after(scale > 0 ? km / scale : km) ?? block;
      key = next;
    }
    runBlockStartKm = block.startKm;
    runBlockWeek = block.week;
    runBlockWeekKey = _runKey(key);
    _persist();
    notifyListeners();
  }

  void applyAdaptive(LoggedSession entry) {
    final id = entry.routineId;
    if (id == null || entry.deload || !adaptiveOn || !trainsLift) return;
    final r = routineById(id);
    if (r == null) return;
    for (final ex in entry.exercises) {
      if (!adaptiveFor(ex.id) || !r.exerciseIds.contains(ex.id) || !ex.hadTarget) continue;
      final mode = modeOf(ex.id);
      if (mode == 'cardio' || mode == 'time') continue;
      final target = LiftTarget(reps: ex.targetReps!, loadKg: ex.targetWeight ?? 0);
      final base = adaptivePhase.putIfAbsent(ex.id, () => target.reps);
      final outcome = advanceLift(
        target: target,
        baseReps: base,
        workingSets: [for (final s in ex.workingSets) (reps: s.reps, loadKg: s.weight)],
        stepKg: liftStep(ex.id),
        priorMisses: missesFor(ex.id, target),
        assisted: isAssisted(ex.id),
      );
      writeLiftTarget(r, ex.id, outcome.target);
    }
  }

  double liftStep(String exerciseId) => progressStep[exerciseId] ?? fromDisplayWeight(weightStep);

  int missesFor(String exerciseId, LiftTarget target) {
    final history = <JudgedLift>[];
    for (final s in sessions.reversed) {
      final ex = s.exercises.where((e) => e.id == exerciseId).firstOrNull;
      if (ex == null) continue;
      if (!ex.hadTarget) break;
      history.add((
        target: LiftTarget(reps: ex.targetReps!, loadKg: ex.targetWeight ?? 0),
        sets: [for (final w in ex.workingSets) (reps: w.reps, loadKg: w.weight)],
      ));
      if (history.length >= 12) break;
    }
    return missedStreak(history, assisted: isAssisted(exerciseId));
  }

  void writeLiftTarget(Routine r, String exerciseId, LiftTarget target) {
    final planned = plannedSets(r, exerciseId);
    if (planned.isEmpty) {
      setPlannedSets(r.id, exerciseId, [
        for (var i = 0; i < routineSets(r, exerciseId); i++)
          PlannedSet(reps: target.reps, weightKg: target.loadKg > 0 ? target.loadKg : null),
      ]);
      return;
    }
    setPlannedSets(r.id, exerciseId, [
      for (final p in planned)
        p.kind == SetKind.warmup
            ? p
            : p.copyWith(reps: target.reps, weightKg: target.loadKg, autoWeight: target.loadKg <= 0),
    ]);
  }
}
