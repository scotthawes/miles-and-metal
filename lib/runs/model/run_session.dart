import '../programmes/programme_model.dart';

enum RunSport { run, ride }

enum RunType { base, threshold, vo2max, anaerobic, sprint, free }

enum RunSource { gps, manual }

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is String) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
  }
  return fallback;
}

class GeoPoint {
  const GeoPoint(this.lat, this.lon, this.eleM, this.ms);

  final double lat;
  final double lon;
  final double? eleM;
  final int ms;

  List<Object?> toJson() => [lat, lon, eleM, ms];

  factory GeoPoint.fromJson(List<dynamic> json) => GeoPoint(
        (json[0] as num).toDouble(),
        (json[1] as num).toDouble(),
        (json[2] as num?)?.toDouble(),
        (json[3] as num).toInt(),
      );
}

class HrSample {
  const HrSample(this.ms, this.bpm);

  final int ms;
  final int bpm;

  List<int> toJson() => [ms, bpm];

  factory HrSample.fromJson(List<dynamic> json) =>
      HrSample((json[0] as num).toInt(), (json[1] as num).toInt());
}

class RunSplit {
  const RunSplit({required this.startMs, required this.distM, required this.durSec});

  final int startMs;
  final int distM;
  final int durSec;

  Map<String, dynamic> toJson() => {'ms': startMs, 'distM': distM, 'durSec': durSec};

  factory RunSplit.fromJson(Map<String, dynamic> json) => RunSplit(
        startMs: (json['ms'] as num).toInt(),
        distM: (json['distM'] as num).toInt(),
        durSec: (json['durSec'] as num).toInt(),
      );
}

class RunLap {
  const RunLap({required this.startMs, required this.distM, required this.manual});

  final int startMs;
  final int distM;
  final bool manual;

  Map<String, dynamic> toJson() =>
      {'ms': startMs, 'distM': distM, 'kind': manual ? 'manual' : 'auto'};

  factory RunLap.fromJson(Map<String, dynamic> json) => RunLap(
        startMs: (json['ms'] as num).toInt(),
        distM: (json['distM'] as num).toInt(),
        manual: json['kind'] == 'manual',
      );
}

class RunSession {
  const RunSession({
    required this.id,
    required this.start,
    required this.end,
    required this.sport,
    required this.type,
    required this.name,
    required this.elapsedSec,
    required this.movingSec,
    required this.distanceM,
    required this.source,
    this.avgHr,
    this.maxHr,
    this.kcal,
    this.route = const [],
    this.hr = const [],
    this.splits = const [],
    this.laps = const [],
    this.interval,
    this.zoneSec = const [],
    this.note = '',
    this.hcRecordId,
    this.migratedFrom,
    this.programmeSlot,
  });

  static const schemaVersion = 1;

  final String id;
  final DateTime start;
  final DateTime end;
  final RunSport sport;
  final RunType type;
  final String name;
  final int elapsedSec;
  final int movingSec;
  final double distanceM;
  final RunSource source;
  final int? avgHr;
  final int? maxHr;
  final int? kcal;
  final List<GeoPoint> route;
  final List<HrSample> hr;
  final List<RunSplit> splits;
  final List<RunLap> laps;
  final Map<String, dynamic>? interval;
  final List<int> zoneSec;
  final String note;
  final String? hcRecordId;
  final String? migratedFrom;
  final ProgrammeSlotRef? programmeSlot;

  Map<String, dynamic> toJson() => {
        'v': schemaVersion,
        'id': id,
        'start': start.toUtc().toIso8601String(),
        'end': end.toUtc().toIso8601String(),
        'sport': sport.name,
        'type': type.name,
        'name': name,
        'elapsedSec': elapsedSec,
        'movingSec': movingSec,
        'distanceM': distanceM,
        'source': source.name,
        if (avgHr != null) 'avgHr': avgHr,
        if (maxHr != null) 'maxHr': maxHr,
        if (kcal != null) 'kcal': kcal,
        if (route.isNotEmpty) 'route': [for (final point in route) point.toJson()],
        if (hr.isNotEmpty) 'hr': [for (final sample in hr) sample.toJson()],
        if (splits.isNotEmpty) 'splits': [for (final split in splits) split.toJson()],
        if (laps.isNotEmpty) 'laps': [for (final lap in laps) lap.toJson()],
        if (interval != null) 'interval': interval,
        if (zoneSec.isNotEmpty) 'zoneSec': zoneSec,
        if (note.isNotEmpty) 'note': note,
        if (hcRecordId != null) 'hcRecordId': hcRecordId,
        if (migratedFrom != null) 'migratedFrom': migratedFrom,
        if (programmeSlot != null) 'programmeSlot': programmeSlot!.toJson(),
      };

  factory RunSession.fromJson(Map<String, dynamic> json) => RunSession(
        id: json['id'] as String,
        start: DateTime.parse(json['start'] as String),
        end: DateTime.parse(json['end'] as String),
        sport: _enumByName(RunSport.values, json['sport'], RunSport.run),
        type: _enumByName(RunType.values, json['type'], RunType.free),
        name: json['name'] as String? ?? '',
        elapsedSec: (json['elapsedSec'] as num?)?.toInt() ?? 0,
        movingSec: (json['movingSec'] as num?)?.toInt() ?? 0,
        distanceM: (json['distanceM'] as num?)?.toDouble() ?? 0,
        source: _enumByName(RunSource.values, json['source'], RunSource.gps),
        avgHr: (json['avgHr'] as num?)?.toInt(),
        maxHr: (json['maxHr'] as num?)?.toInt(),
        kcal: (json['kcal'] as num?)?.toInt(),
        route: [
          for (final point in (json['route'] as List?) ?? const [])
            GeoPoint.fromJson(point as List<dynamic>),
        ],
        hr: [
          for (final sample in (json['hr'] as List?) ?? const [])
            HrSample.fromJson(sample as List<dynamic>),
        ],
        splits: [
          for (final split in (json['splits'] as List?) ?? const [])
            RunSplit.fromJson(split as Map<String, dynamic>),
        ],
        laps: [
          for (final lap in (json['laps'] as List?) ?? const [])
            RunLap.fromJson(lap as Map<String, dynamic>),
        ],
        interval: (json['interval'] as Map?)?.cast<String, dynamic>(),
        zoneSec: [for (final seconds in (json['zoneSec'] as List?) ?? const []) (seconds as num).toInt()],
        note: json['note'] as String? ?? '',
        hcRecordId: json['hcRecordId'] as String?,
        migratedFrom: json['migratedFrom'] as String?,
        programmeSlot: ProgrammeSlotRef.tryParse(json['programmeSlot']),
      );

  RunSession withHr({required int? avgHr, required int? maxHr, List<HrSample>? hr}) => RunSession(
        id: id,
        start: start,
        end: end,
        sport: sport,
        type: type,
        name: name,
        elapsedSec: elapsedSec,
        movingSec: movingSec,
        distanceM: distanceM,
        source: source,
        avgHr: avgHr,
        maxHr: maxHr,
        kcal: kcal,
        route: route,
        hr: hr ?? this.hr,
        splits: splits,
        laps: laps,
        interval: interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: programmeSlot,
      );

  RunSession withZoneSec(List<int> zoneSec) => RunSession(
        id: id,
        start: start,
        end: end,
        sport: sport,
        type: type,
        name: name,
        elapsedSec: elapsedSec,
        movingSec: movingSec,
        distanceM: distanceM,
        source: source,
        avgHr: avgHr,
        maxHr: maxHr,
        kcal: kcal,
        route: route,
        hr: hr,
        splits: splits,
        laps: laps,
        interval: interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: programmeSlot,
      );

  RunSession withName(String value) => _copy(name: value);

  RunSession withType(RunType value) => _copy(type: value);

  RunSession withInterval(Map<String, dynamic> value) => _copy(newInterval: value);

  RunSession withHcRecordId(String value) => _copy(newHcRecordId: value);

  RunSession withProgrammeSlot(ProgrammeSlotRef? value) => _copy(newProgrammeSlot: value, replaceProgrammeSlot: true);

  RunSession withTiming({required int elapsedSec, required int movingSec, List<RunSplit>? splits}) => RunSession(
        id: id,
        start: start,
        end: end,
        sport: sport,
        type: type,
        name: name,
        elapsedSec: elapsedSec,
        movingSec: movingSec,
        distanceM: distanceM,
        source: source,
        avgHr: avgHr,
        maxHr: maxHr,
        kcal: kcal,
        route: route,
        hr: hr,
        splits: splits ?? this.splits,
        laps: laps,
        interval: interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: programmeSlot,
      );

  RunSession _copy({
    String? name,
    RunType? type,
    Map<String, dynamic>? newInterval,
    String? newHcRecordId,
    ProgrammeSlotRef? newProgrammeSlot,
    bool replaceProgrammeSlot = false,
  }) =>
      RunSession(
        id: id,
        start: start,
        end: end,
        sport: sport,
        type: type ?? this.type,
        name: name ?? this.name,
        elapsedSec: elapsedSec,
        movingSec: movingSec,
        distanceM: distanceM,
        source: source,
        avgHr: avgHr,
        maxHr: maxHr,
        kcal: kcal,
        route: route,
        hr: hr,
        splits: splits,
        laps: laps,
        interval: newInterval ?? interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: newHcRecordId ?? hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: replaceProgrammeSlot ? newProgrammeSlot : programmeSlot,
      );
}