import '../runs/programmes/programme_model.dart';
import 'workout.dart';

class SessionSet {
  SessionSet(this.reps, this.weight, this.done,
      {this.kind = SetKind.normal, this.rpe, this.sec, this.km, this.rest, this.note = ''});
  int reps;
  String note;
  int? rest;
  double weight;
  bool done;
  SetKind kind;
  double? rpe;
  int? sec;
  double? km;

  bool get counts => kind != SetKind.warmup;

  LoggedSet get logged => LoggedSet(reps, weight, kind: kind, rpe: rpe, sec: sec, km: km, note: note.trim());

  SessionSet copy({bool done = false}) => SessionSet(reps, weight, done,
      kind: kind, rpe: rpe, sec: sec, km: km, rest: rest, note: note);

  Map<String, dynamic> toJson() => {
        'r': reps,
        'w': weight,
        'd': done,
        if (kind != SetKind.normal) 'k': kind.index,
        if (rpe != null) 'e': rpe,
        if (sec != null) 't': sec,
        if (km != null) 'km': km,
        if (rest != null) 'rs': rest,
        if (note.isNotEmpty) 'n': note,
      };
  factory SessionSet.fromJson(Map<String, dynamic> j) => SessionSet(
        (numOfOrNull(j['r']) ?? 0).toInt(),
        (numOfOrNull(j['w']) ?? 0).toDouble(),
        j['d'] == true,
        kind: setKindFrom(j['k']),
        rpe: numOfOrNull(j['e'])?.toDouble(),
        sec: numOfOrNull(j['t'])?.toInt(),
        km: numOfOrNull(j['km'])?.toDouble(),
        rest: numOfOrNull(j['rs'])?.toInt().clamp(0, 3600),
        note: stringOfOrEmpty(j['n']),
      );
}

class SessionExercise {
  SessionExercise(this.id, this.name, this.primary, this.sets,
      {this.linkedNext = false, this.swappedFrom, this.targetReps, this.targetWeight});
  final String id;
  final String name;
  final String primary;
  final List<SessionSet> sets;
  bool linkedNext;
  final String? swappedFrom;
  final int? targetReps;
  final double? targetWeight;

  bool get hasUndone => sets.any((s) => s.counts && !s.done);

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': name,
        'p': primary,
        's': sets.map((s) => s.toJson()).toList(),
        if (linkedNext) 'l': true,
        if (swappedFrom != null) 'sw': swappedFrom,
        if (targetReps != null) 'tr': targetReps,
        if (targetWeight != null) 'tw': targetWeight,
      };
  factory SessionExercise.fromJson(Map<String, dynamic> j) => SessionExercise(
        stringOfOrEmpty(j['id']),
        stringOfOrEmpty(j['n']),
        stringOfOrEmpty(j['p']),
        salvageListOf(j['s'], SessionSet.fromJson),
        linkedNext: j['l'] == true,
        swappedFrom: j['sw'] == null ? null : stringOfOrEmpty(j['sw']),
        targetReps: numOfOrNull(j['tr'])?.toInt(),
        targetWeight: numOfOrNull(j['tw'])?.toDouble(),
      );
}

class WorkoutSession {
  WorkoutSession();

  List<SessionExercise> exercises = [];
  int currentIndex = 0;
  bool complete = false;
  bool manual = false;
  bool deload = false;
  String? routineId;
  ProgrammeSlotRef? programmeSlot;
  String? name;
  DateTime? loggedAt;
  DateTime? restEndsAt;
  int? restFrozen;
  int? summaryVolume;
  int? summarySets;
  int? summaryDuration;

  int? get restRemaining {
    final frozen = restFrozen;
    if (frozen != null) return frozen;
    final end = restEndsAt;
    if (end == null) return null;
    final left = end.difference(DateTime.now()).inMilliseconds;
    return left <= 0 ? null : (left / 1000).ceil();
  }

  void clearRest() {
    restEndsAt = null;
    restFrozen = null;
  }

  Map<String, dynamic> toJson() => {
        'ex': exercises.map((e) => e.toJson()).toList(),
        'i': currentIndex,
        'c': complete,
        if (manual) 'm': true,
        if (deload) 'dl': true,
        if (routineId != null) 'r': routineId,
        if (programmeSlot != null) 'ps': programmeSlot!.toJson(),
        if (name != null) 'n': name,
        'at': loggedAt?.toIso8601String(),
        if (restEndsAt != null) 're': restEndsAt!.toIso8601String(),
        if (restFrozen != null) 'rf': restFrozen,
        'sv': summaryVolume,
        'ss': summarySets,
        'sd': summaryDuration,
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> j) => WorkoutSession()
    ..exercises = salvageListOf(j['ex'], SessionExercise.fromJson)
    ..currentIndex = numOfOrNull(j['i'])?.toInt() ?? 0
    ..complete = j['c'] == true
    ..manual = j['m'] == true
    ..deload = j['dl'] == true
    ..routineId = j['r'] == null ? null : stringOfOrEmpty(j['r'])
    ..programmeSlot = ProgrammeSlotRef.tryParse(j['ps'])
    ..name = j['n'] == null ? null : stringOfOrEmpty(j['n'])
    ..loggedAt = DateTime.tryParse(j['at'] is String ? j['at'] as String : '')
    ..restEndsAt = DateTime.tryParse(j['re'] is String ? j['re'] as String : '')
    ..restFrozen = numOfOrNull(j['rf'])?.toInt()
    ..summaryVolume = numOfOrNull(j['sv'])?.toInt()
    ..summarySets = numOfOrNull(j['ss'])?.toInt()
    ..summaryDuration = numOfOrNull(j['sd'])?.toInt();
}
