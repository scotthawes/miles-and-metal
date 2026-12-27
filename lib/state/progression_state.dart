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
    on FitCore, LibraryState, SettingsState, RoutinesState, AdaptiveFlags, TrainingProfile {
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

  RunningBlock? get runningBlock {
    final start = runBlockStartKm;
    if (start == null || start <= 0) return null;
    return RunningBlock(startKm: start, week: runBlockWeek.clamp(1, RunningBlock.span));
  }

  bool get hasRunningGoal => adaptiveOn && trainsDistance && runningBlock != null;

  double? get weeklyRunTargetKm => hasRunningGoal ? runningBlock!.targetKm : null;

  double? get weeklyRunNextKm {
    final block = runningBlock;
    if (!hasRunningGoal || block == null) return null;
    final next = block.after(block.targetKm);
    return next?.targetKm ?? block.targetKm;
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
      block = block.after(km) ?? block;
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
