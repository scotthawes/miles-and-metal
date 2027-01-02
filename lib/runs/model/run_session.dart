import '../programmes/programme_model.dart';

enum RunSport { run, ride }

enum RunType { base, threshold, vo2max, anaerobic, sprint, free }

enum RunSource { gps, manual, imported }

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is String) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
  }
  return fallback;
}

// Salvage-oriented coercions for decoding run files written by older (or
// hand-edited) versions: a legacy file should come back with defaults for
// what it lacks rather than vanish from the list.
num? _num(Object? value) => switch (value) {
      num n => n,
      String s => num.tryParse(s),
      _ => null,
    };

String _string(Object? value) => value is String ? value : value == null ? '' : '$value';

T? _tryParse<T>(Object? value, T Function(Object?) parse) {
  try {
    return parse(value);
  } catch (_) {
    return null;
  }
}

DateTime _dateOr(Object? value, DateTime fallback) => switch (value) {
      String s => DateTime.tryParse(s) ?? fallback,
      num n => DateTime.fromMillisecondsSinceEpoch(n.round(), isUtc: true),
      _ => fallback,
    };

class GeoPoint {
  const GeoPoint(this.lat, this.lon, this.eleM, this.ms);

  final double lat;
  final double lon;
  final double? eleM;
  final int ms;

  List<Object?> toJson() => [lat, lon, eleM, ms];

  factory GeoPoint.fromJson(List<dynamic> json) => GeoPoint(
        (_num(json[0]) ?? (throw const FormatException('lat'))).toDouble(),
        (_num(json[1]) ?? (throw const FormatException('lon'))).toDouble(),
        _num(json[2])?.toDouble(),
        (_num(json[3]) ?? (throw const FormatException('ms'))).toInt(),
      );
}

class HrSample {
  const HrSample(this.ms, this.bpm);

  final int ms;
  final int bpm;

  List<int> toJson() => [ms, bpm];

  factory HrSample.fromJson(List<dynamic> json) => HrSample(
        (_num(json[0]) ?? (throw const FormatException('ms'))).toInt(),
        (_num(json[1]) ?? (throw const FormatException('bpm'))).toInt(),
      );
}

class CadenceSample {
  const CadenceSample(this.ms, this.spm);

  final int ms;
  final int spm;

  List<int> toJson() => [ms, spm];

  factory CadenceSample.fromJson(List<dynamic> json) => CadenceSample(
        (_num(json[0]) ?? (throw const FormatException('ms'))).toInt(),
        (_num(json[1]) ?? (throw const FormatException('spm'))).toInt(),
      );
}

class RunSplit {
  const RunSplit({required this.startMs, required this.distM, required this.durSec});

  final int startMs;
  final int distM;
  final int durSec;

  Map<String, dynamic> toJson() => {'ms': startMs, 'distM': distM, 'durSec': durSec};

  factory RunSplit.fromJson(Map<String, dynamic> json) => RunSplit(
        startMs: (_num(json['ms']) ?? (throw const FormatException('ms'))).toInt(),
        distM: (_num(json['distM']) ?? (throw const FormatException('distM'))).toInt(),
        durSec: (_num(json['durSec']) ?? 0).toInt(),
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
        startMs: (_num(json['ms']) ?? (throw const FormatException('ms'))).toInt(),
        distM: (_num(json['distM']) ?? (throw const FormatException('distM'))).toInt(),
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
    this.avgCadence,
    this.maxCadence,
    this.kcal,
    this.route = const [],
    this.hr = const [],
    this.cadence = const [],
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
  final int? avgCadence;
  final int? maxCadence;
  final int? kcal;
  final List<GeoPoint> route;
  final List<HrSample> hr;
  final List<CadenceSample> cadence;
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
        if (avgCadence != null) 'avgCadence': avgCadence,
        if (maxCadence != null) 'maxCadence': maxCadence,
        if (kcal != null) 'kcal': kcal,
        if (route.isNotEmpty) 'route': [for (final point in route) point.toJson()],
        if (hr.isNotEmpty) 'hr': [for (final sample in hr) sample.toJson()],
        if (cadence.isNotEmpty) 'cadence': [for (final sample in cadence) sample.toJson()],
        if (splits.isNotEmpty) 'splits': [for (final split in splits) split.toJson()],
        if (laps.isNotEmpty) 'laps': [for (final lap in laps) lap.toJson()],
        if (interval != null) 'interval': interval,
        if (zoneSec.isNotEmpty) 'zoneSec': zoneSec,
        if (note.isNotEmpty) 'note': note,
        if (hcRecordId != null) 'hcRecordId': hcRecordId,
        if (migratedFrom != null) 'migratedFrom': migratedFrom,
        if (programmeSlot != null) 'programmeSlot': programmeSlot!.toJson(),
      };

  factory RunSession.fromJson(Map<String, dynamic> json) {
    final start = _dateOr(json['start'], DateTime.utc(1970));
    // Legacy salvage: malformed entries inside route/hr/splits/laps are
    // skipped individually instead of failing the whole run, and scalar
    // fields tolerate numeric strings and missing values with defaults.
    List<T> salvage<T>(Object? raw, T Function(Object?) parse) {
      if (raw is! List) return const [];
      return [
        for (final entry in raw) ?_tryParse(entry, parse),
      ];
    }

    final id = _string(json['id']);
    if (id.isEmpty) throw const FormatException('run id missing');

    return RunSession(
      id: id,
      start: start,
      end: _dateOr(json['end'], start),
      sport: _enumByName(RunSport.values, json['sport'], RunSport.run),
      type: _enumByName(RunType.values, json['type'], RunType.free),
      name: _string(json['name']),
      elapsedSec: _num(json['elapsedSec'])?.toInt() ?? 0,
      movingSec: _num(json['movingSec'])?.toInt() ?? 0,
      distanceM: _num(json['distanceM'])?.toDouble() ?? 0,
      source: _enumByName(RunSource.values, json['source'], RunSource.gps),
      avgHr: _num(json['avgHr'])?.toInt(),
      maxHr: _num(json['maxHr'])?.toInt(),
      avgCadence: _num(json['avgCadence'])?.toInt(),
      maxCadence: _num(json['maxCadence'])?.toInt(),
      kcal: _num(json['kcal'])?.toInt(),
      route: salvage(json['route'], (e) => GeoPoint.fromJson((e as List).cast<dynamic>())),
      hr: salvage(json['hr'], (e) => HrSample.fromJson((e as List).cast<dynamic>())),
      cadence: salvage(json['cadence'], (e) => CadenceSample.fromJson((e as List).cast<dynamic>())),
      splits: salvage(json['splits'], (e) => RunSplit.fromJson((e as Map).cast<String, dynamic>())),
      laps: salvage(json['laps'], (e) => RunLap.fromJson((e as Map).cast<String, dynamic>())),
      interval: (json['interval'] as Map?)?.cast<String, dynamic>(),
      zoneSec: [
        for (final seconds in (json['zoneSec'] as List?) ?? const [])
          if (_num(seconds) != null) _num(seconds)!.toInt(),
      ],
      note: _string(json['note']),
      hcRecordId: json['hcRecordId'] == null ? null : _string(json['hcRecordId']),
      migratedFrom: json['migratedFrom'] == null ? null : _string(json['migratedFrom']),
      programmeSlot: ProgrammeSlotRef.tryParse(json['programmeSlot']),
    );
  }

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
        avgCadence: avgCadence,
        maxCadence: maxCadence,
        kcal: kcal,
        route: route,
        hr: hr ?? this.hr,
        cadence: cadence,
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
        avgCadence: avgCadence,
        maxCadence: maxCadence,
        kcal: kcal,
        route: route,
        hr: hr,
        cadence: cadence,
        splits: splits,
        laps: laps,
        interval: interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: programmeSlot,
      );

  RunSession withCadence({required int? avgCadence, required int? maxCadence, List<CadenceSample>? cadence}) => RunSession(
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
        avgCadence: avgCadence,
        maxCadence: maxCadence,
        kcal: kcal,
        route: route,
        hr: hr,
        cadence: cadence ?? this.cadence,
        splits: splits,
        laps: laps,
        interval: interval,
        zoneSec: zoneSec,
        note: note,
        hcRecordId: hcRecordId,
        migratedFrom: migratedFrom,
        programmeSlot: programmeSlot,
      );

  RunSession withAvgCadence(int? value) => _copy(newAvgCadence: value, replaceAvgCadence: true);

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
        avgCadence: avgCadence,
        maxCadence: maxCadence,
        kcal: kcal,
        route: route,
        hr: hr,
        cadence: cadence,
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
    int? newAvgCadence,
    bool replaceAvgCadence = false,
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
        avgCadence: replaceAvgCadence ? newAvgCadence : avgCadence,
        maxCadence: maxCadence,
        kcal: kcal,
        route: route,
        hr: hr,
        cadence: cadence,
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