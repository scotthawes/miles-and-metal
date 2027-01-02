import 'programme_catalogue.dart';

enum ProgrammeWarningCode {
  exerciseNotInCatalog,
  noEquipmentSubstitute,
  equipmentSubstituted,
  familyGoalMismatch,
  unknownFamily,
  sessionMinutesCapped,
  noAvailableWeekdays,
  eventDateGymOnly,
  eventDateBeforeStart,
  eventDateFitted,
  gymTemplateReduced,
  preferredStrengthUnavailable,
  strengthReducedFromTo,
  runningSessionsReduced,
  strengthReducedTo,
  strengthBeforeKeyRun,
  preferredLongDayUnavailable,
}

class ProgrammeWarning {
  const ProgrammeWarning._(
    this.code, {
    this.name,
    this.exerciseId,
    this.exerciseName,
    this.substituteId,
    this.substituteName,
    this.equipment,
    this.familyName,
    this.familyId,
    this.goalType,
    this.runGoal,
    this.minutes,
    this.weeks,
    this.minWeeks,
    this.maxWeeks,
    this.availableDays,
    this.templateDays,
    this.count,
    this.from,
    this.to,
    this.weekday,
    this.nextWeekday,
  });

  const ProgrammeWarning.exerciseNotInCatalog(String name)
    : this._(ProgrammeWarningCode.exerciseNotInCatalog, name: name);

  const ProgrammeWarning.noEquipmentSubstitute({
    required String exerciseId,
    required String exerciseName,
    required EquipmentTier equipment,
  }) : this._(
         ProgrammeWarningCode.noEquipmentSubstitute,
         exerciseId: exerciseId,
         exerciseName: exerciseName,
         equipment: equipment,
       );

  const ProgrammeWarning.equipmentSubstituted({
    required String exerciseId,
    required String exerciseName,
    required String substituteId,
    required String substituteName,
    required EquipmentTier equipment,
  }) : this._(
         ProgrammeWarningCode.equipmentSubstituted,
         exerciseId: exerciseId,
         exerciseName: exerciseName,
         substituteId: substituteId,
         substituteName: substituteName,
         equipment: equipment,
       );

  const ProgrammeWarning.familyGoalMismatch(
    String familyName,
    ProgrammeGoalType goalType,
    RunDistanceGoal runGoal,
  ) : this._(
        ProgrammeWarningCode.familyGoalMismatch,
        familyName: familyName,
        goalType: goalType,
        runGoal: runGoal,
      );

  const ProgrammeWarning.unknownFamily(String familyId)
    : this._(ProgrammeWarningCode.unknownFamily, familyId: familyId);

  const ProgrammeWarning.sessionMinutesCapped(int minutes)
    : this._(ProgrammeWarningCode.sessionMinutesCapped, minutes: minutes);

  const ProgrammeWarning.noAvailableWeekdays() : this._(ProgrammeWarningCode.noAvailableWeekdays);

  const ProgrammeWarning.eventDateGymOnly() : this._(ProgrammeWarningCode.eventDateGymOnly);

  const ProgrammeWarning.eventDateBeforeStart() : this._(ProgrammeWarningCode.eventDateBeforeStart);

  const ProgrammeWarning.eventDateFitted({required int weeks, required int minWeeks, required int maxWeeks})
    : this._(ProgrammeWarningCode.eventDateFitted, weeks: weeks, minWeeks: minWeeks, maxWeeks: maxWeeks);

  const ProgrammeWarning.gymTemplateReduced({
    required int availableDays,
    required int templateDays,
    required int count,
  }) : this._(
         ProgrammeWarningCode.gymTemplateReduced,
         availableDays: availableDays,
         templateDays: templateDays,
         count: count,
       );

  const ProgrammeWarning.preferredStrengthUnavailable()
    : this._(ProgrammeWarningCode.preferredStrengthUnavailable);

  const ProgrammeWarning.strengthReducedFromTo({required int from, required int to})
    : this._(ProgrammeWarningCode.strengthReducedFromTo, from: from, to: to);

  const ProgrammeWarning.runningSessionsReduced(int count)
    : this._(ProgrammeWarningCode.runningSessionsReduced, count: count);

  const ProgrammeWarning.strengthReducedTo(int count)
    : this._(ProgrammeWarningCode.strengthReducedTo, count: count);

  const ProgrammeWarning.strengthBeforeKeyRun({required int weekday, required int nextWeekday})
    : this._(ProgrammeWarningCode.strengthBeforeKeyRun, weekday: weekday, nextWeekday: nextWeekday);

  const ProgrammeWarning.preferredLongDayUnavailable()
    : this._(ProgrammeWarningCode.preferredLongDayUnavailable);

  final ProgrammeWarningCode code;
  final String? name;
  final String? exerciseId;
  final String? exerciseName;
  final String? substituteId;
  final String? substituteName;
  final EquipmentTier? equipment;
  final String? familyName;
  final String? familyId;
  final ProgrammeGoalType? goalType;
  final RunDistanceGoal? runGoal;
  final int? minutes;
  final int? weeks;
  final int? minWeeks;
  final int? maxWeeks;
  final int? availableDays;
  final int? templateDays;
  final int? count;
  final int? from;
  final int? to;
  final int? weekday;
  final int? nextWeekday;

  @override
  bool operator ==(Object other) =>
      other is ProgrammeWarning &&
      other.code == code &&
      other.name == name &&
      other.exerciseId == exerciseId &&
      other.exerciseName == exerciseName &&
      other.substituteId == substituteId &&
      other.substituteName == substituteName &&
      other.equipment == equipment &&
      other.familyName == familyName &&
      other.familyId == familyId &&
      other.goalType == goalType &&
      other.runGoal == runGoal &&
      other.minutes == minutes &&
      other.weeks == weeks &&
      other.minWeeks == minWeeks &&
      other.maxWeeks == maxWeeks &&
      other.availableDays == availableDays &&
      other.templateDays == templateDays &&
      other.count == count &&
      other.from == from &&
      other.to == to &&
      other.weekday == weekday &&
      other.nextWeekday == nextWeekday;

  @override
  int get hashCode => Object.hash(
    code,
    name,
    exerciseId,
    exerciseName,
    substituteId,
    substituteName,
    equipment,
    familyName,
    familyId,
    goalType,
    runGoal,
    minutes,
    weeks,
    minWeeks,
    maxWeeks,
    availableDays,
    templateDays,
    count,
    from,
    to,
    weekday,
    nextWeekday,
  );
}

enum ProgrammeSourceNoteKind { family, disclaimer }

class ProgrammeSourceNote {
  const ProgrammeSourceNote._(this.kind, this.familyId);

  const ProgrammeSourceNote.family(String familyId) : this._(ProgrammeSourceNoteKind.family, familyId);

  const ProgrammeSourceNote.disclaimer() : this._(ProgrammeSourceNoteKind.disclaimer, '');

  final ProgrammeSourceNoteKind kind;
  final String familyId;

  @override
  bool operator ==(Object other) =>
      other is ProgrammeSourceNote && other.kind == kind && other.familyId == familyId;

  @override
  int get hashCode => Object.hash(kind, familyId);
}
