part of 'fit_state.dart';

mixin ProgrammeGenerationState
    on FitCore, LibraryState, TrainingProfile, IntervalState, RoutinesState, ProgrammeState {
  ProgrammeSetupSuggestion suggestProgrammeSetup({DateTime? now}) => ProgrammeGenerator.suggestSetup(
        sessions: sessions,
        runs: TrainingLog.instance.runs,
        now: now ?? DateTime.now(),
        disciplines: disciplines,
        aim: aim,
      );

  ProgrammeGenerationResult generateProgramme(ProgrammeSetup setup, {DateTime? now}) =>
      ProgrammeGenerator.generate(
        setup: setup,
        catalog: allExercises,
        modeOf: modeOf,
        now: now ?? DateTime.now(),
      );

  ({int routines, int runSessions, String programmeId}) saveGeneratedProgramme(
    ProgrammeGenerationResult result, {
    bool activate = true,
  }) {
    for (final routine in result.routines) {
      final index = routines.indexWhere((existing) => existing.id == routine.id);
      if (index < 0) {
        routines.add(routine);
      } else {
        routines[index] = routine;
      }
    }
    for (final template in result.runSessions) {
      final index = intervalTemplates.indexWhere((existing) => existing.id == template.id);
      if (index < 0) {
        intervalTemplates.add(template);
      } else {
        intervalTemplates[index] = template;
      }
    }
    final index = programmes.indexWhere((existing) => existing.id == result.programme.id);
    if (index < 0) {
      programmes.add(result.programme);
    } else {
      programmes[index] = result.programme;
    }
    if (activate) activeProgrammeId = result.programme.id;
    _persist();
    syncTrainReminder();
    notifyListeners();
    return (
      routines: result.routines.length,
      runSessions: result.runSessions.length,
      programmeId: result.programme.id,
    );
  }

  ProgrammeGenerationResult generateAndSaveProgramme(
    ProgrammeSetup setup, {
    bool activate = true,
    DateTime? now,
  }) {
    final result = generateProgramme(setup, now: now);
    saveGeneratedProgramme(result, activate: activate);
    return result;
  }
}
