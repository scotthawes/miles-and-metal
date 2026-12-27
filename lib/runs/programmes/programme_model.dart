/// A multi-week running-centric programme: ordered weeks of phases, each
/// holding ordered day slots that reference a run session or a strength
/// routine. Distinct from the repeating weekday `weeklyPlan` and the adaptive
/// `RunningBlock`.
class Programme {
  const Programme({
    required this.id,
    required this.name,
    this.notes = '',
    this.source,
    this.licence,
    this.weeks = const [],
    this.startDate,
  });

  final String id;
  final String name;
  final String notes;
  final String? source;
  final String? licence;
  final List<ProgrammeWeek> weeks;
  final DateTime? startDate;

  String get startDay => startDate == null ? '' : programmeDayString(startDate!);

  Programme copyWith({
    String? name,
    String? notes,
    String? source,
    String? licence,
    List<ProgrammeWeek>? weeks,
    DateTime? startDate,
    bool clearStartDate = false,
  }) =>
      Programme(
        id: id,
        name: name ?? this.name,
        notes: notes ?? this.notes,
        source: source ?? this.source,
        licence: licence ?? this.licence,
        weeks: weeks ?? this.weeks,
        startDate: clearStartDate ? null : (startDate ?? this.startDate),
      );

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'name': name,
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (source != null && source!.trim().isNotEmpty) 'source': source!.trim(),
        if (licence != null && licence!.trim().isNotEmpty) 'licence': licence!.trim(),
        'weeks': [for (final week in weeks) week.toJson()],
        if (startDate != null) 'startDate': startDay,
      };

  factory Programme.fromJson(Map<String, dynamic> json) => Programme(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        notes: json['notes'] as String? ?? '',
        source: json['source'] as String?,
        licence: json['licence'] as String?,
        weeks: [
          for (final week in (json['weeks'] as List?) ?? const [])
            if (week is Map) ProgrammeWeek.fromJson(week.cast<String, dynamic>()),
        ],
        startDate: programmeParseDay(json['startDate']),
      );
}

class ProgrammeWeek {
  const ProgrammeWeek({this.phase = '', this.days = const {}});

  /// Phase label, e.g. base, build, peak or taper. Named "phase" rather than
  /// "block" so it does not collide with the adaptive Running block.
  final String phase;

  /// Ordered weekday (1 = Monday .. 7 = Sunday) to ordered slots.
  final Map<int, List<ProgrammeSlot>> days;

  List<ProgrammeSlot> slotsOn(int weekday) => days[weekday] ?? const [];

  Map<String, dynamic> toJson() => {
        if (phase.trim().isNotEmpty) 'phase': phase.trim(),
        'days': {
          for (final entry in days.entries)
            if (entry.key >= 1 && entry.key <= 7)
              '${entry.key}': [for (final slot in entry.value) slot.toJson()],
        },
      };

  factory ProgrammeWeek.fromJson(Map<String, dynamic> json) {
    final days = <int, List<ProgrammeSlot>>{};
    final rawDays = json['days'];
    if (rawDays is Map) {
      for (final entry in rawDays.entries) {
        final weekday = int.tryParse(entry.key.toString());
        if (weekday == null || weekday < 1 || weekday > 7) continue;
        final list = entry.value;
        if (list is! List) continue;
        days[weekday] = [
          for (final slot in list)
            if (slot is Map) ProgrammeSlot.fromJson(slot.cast<String, dynamic>()),
        ];
      }
    }
    return ProgrammeWeek(phase: json['phase'] as String? ?? '', days: days);
  }
}

/// One scheduled item on a day: a run session id or a routine id. A corrupt or
/// missing reference is kept as an empty slot rather than crashing loading;
/// [isValid] and the state helpers report it as missing.
class ProgrammeSlot {
  const ProgrammeSlot({this.runSessionId, this.routineId, this.label = ''});

  const ProgrammeSlot.run(String id, {this.label = ''})
      : runSessionId = id,
        routineId = null;

  const ProgrammeSlot.routine(String id, {this.label = ''})
      : runSessionId = null,
        routineId = id;

  final String? runSessionId;
  final String? routineId;
  final String label;

  bool get isRun => runSessionId != null && runSessionId!.isNotEmpty;
  bool get isStrength => routineId != null && routineId!.isNotEmpty;
  bool get isValid => isRun || isStrength;

  Map<String, dynamic> toJson() => {
        if (isRun) 'runSessionId': runSessionId,
        if (isStrength) 'routineId': routineId,
        if (label.trim().isNotEmpty) 'label': label.trim(),
      };

  factory ProgrammeSlot.fromJson(Map<String, dynamic> json) {
    final run = json['runSessionId'] as String?;
    final routine = json['routineId'] as String?;
    return ProgrammeSlot(
      runSessionId: run == null || run.isEmpty ? null : run,
      routineId: routine == null || routine.isEmpty ? null : routine,
      label: json['label'] as String? ?? '',
    );
  }
}

class ProgrammeCompletion {
  const ProgrammeCompletion({required this.completedAt, this.linkedId});

  final DateTime completedAt;

  /// Optional linked run id or saved activity id (e.g. a saved run or a
  /// filed strength session). Null when the slot was marked done manually.
  final String? linkedId;

  Map<String, dynamic> toJson() => {
        'at': completedAt.toIso8601String(),
        if (linkedId != null && linkedId!.isNotEmpty) 'id': linkedId,
      };

  factory ProgrammeCompletion.fromJson(Map<String, dynamic> json) =>
      ProgrammeCompletion(
        completedAt: DateTime.tryParse(json['at'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        linkedId: (json['id'] ?? json['linkedId']) as String?,
      );
}

/// Stable key for a completion entry: programme + week index + weekday + slot
/// index within that day.
String programmeSlotKey(String programmeId, int weekIndex, int weekday, int slotIndex) =>
    '$programmeId|$weekIndex|$weekday|$slotIndex';

/// Reference to one scheduled programme slot. Carried on a run or an active
/// strength session so saving it can link the completion once.
class ProgrammeSlotRef {
  const ProgrammeSlotRef({
    required this.programmeId,
    required this.weekIndex,
    required this.weekday,
    required this.slotIndex,
  });

  final String programmeId;
  final int weekIndex;
  final int weekday;
  final int slotIndex;

  String get key => programmeSlotKey(programmeId, weekIndex, weekday, slotIndex);

  Map<String, dynamic> toJson() => {
        'programmeId': programmeId,
        'weekIndex': weekIndex,
        'weekday': weekday,
        'slotIndex': slotIndex,
      };

  static ProgrammeSlotRef? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final pid = raw['programmeId'];
    final week = raw['weekIndex'];
    final day = raw['weekday'];
    final slot = raw['slotIndex'];
    if (pid is! String || pid.isEmpty || week is! num || day is! num || slot is! num) {
      return null;
    }
    return ProgrammeSlotRef(
      programmeId: pid,
      weekIndex: week.toInt(),
      weekday: day.toInt(),
      slotIndex: slot.toInt(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ProgrammeSlotRef &&
      other.programmeId == programmeId &&
      other.weekIndex == weekIndex &&
      other.weekday == weekday &&
      other.slotIndex == slotIndex;

  @override
  int get hashCode => Object.hash(programmeId, weekIndex, weekday, slotIndex);

  @override
  String toString() => 'ProgrammeSlotRef($key)';
}

String programmeDayString(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

DateTime? programmeParseDay(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}
