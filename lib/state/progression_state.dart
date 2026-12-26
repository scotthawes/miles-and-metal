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
