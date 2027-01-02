import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

import '../analysis/best_efforts.dart';
import '../model/run_session.dart';

class RunSummary {
  const RunSummary({
    required this.id,
    required this.start,
    required this.sport,
    required this.type,
    required this.name,
    required this.distanceM,
    required this.movingSec,
    this.avgHr,
    this.maxHr,
    this.efforts = const [],
  });

  final String id;
  final DateTime start;
  final RunSport sport;
  final RunType type;
  final String name;
  final double distanceM;
  final int movingSec;
  final int? avgHr;
  final int? maxHr;
  final List<BestEffort> efforts;

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.toUtc().toIso8601String(),
        'sport': sport.name,
        'type': type.name,
        'name': name,
        'distanceM': distanceM,
        'movingSec': movingSec,
        if (avgHr != null) 'avgHr': avgHr,
        if (maxHr != null) 'maxHr': maxHr,
        if (efforts.isNotEmpty) 'efforts': [for (final effort in efforts) effort.toJson()],
      };

  factory RunSummary.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final start = DateTime.parse(json['start'] as String);
    return RunSummary(
      id: id,
      start: start,
      sport: RunSport.values.firstWhere(
        (value) => value.name == json['sport'],
        orElse: () => RunSport.run,
      ),
      type: RunType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => RunType.free,
      ),
      name: json['name'] as String? ?? '',
      distanceM: (json['distanceM'] as num?)?.toDouble() ?? 0,
      movingSec: (json['movingSec'] as num?)?.toInt() ?? 0,
      avgHr: (json['avgHr'] as num?)?.toInt(),
      maxHr: (json['maxHr'] as num?)?.toInt(),
      efforts: [
        for (final raw in (json['efforts'] as List?) ?? const [])
          ?BestEffort.tryFromJson(raw, runId: id, runStart: start),
      ],
    );
  }

  factory RunSummary.of(RunSession run) => RunSummary(
        id: run.id,
        start: run.start,
        sport: run.sport,
        type: run.type,
        name: run.name,
        distanceM: run.distanceM,
        movingSec: run.movingSec,
        avgHr: run.avgHr,
        maxHr: run.maxHr,
        efforts: bestEffortsInRun(run),
      );
}

Map<BestEffortDistance, BestEffort> personalBests(List<RunSummary> runs) {
  final bests = <BestEffortDistance, BestEffort>{};
  for (final run in runs) {
    for (final effort in run.efforts) {
      final current = bests[effort.distance];
      if (current == null || compareBestEfforts(effort, current) < 0) {
        bests[effort.distance] = effort;
      }
    }
  }
  return bests;
}

class RunStore {
  RunStore();

  RunStore.forTesting(this._dir);

  static RunStore instance = RunStore();

  static const _indexName = 'index.json';
  static const _indexVersion = 2;

  Directory? _dir;
  bool _unavailable = false;

  Future<void> init() async {
    final dir = _dir ?? Directory('${(await getApplicationDocumentsDirectory()).path}/runs');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _dir = dir;
  }

  Future<bool> _ready() async {
    if (_unavailable) return false;
    try {
      await init();
      return true;
    } catch (error) {
      debugPrint('RunStore unavailable: $error');
      _unavailable = true;
      return false;
    }
  }

  String _path(String name) => '${_dir!.path}/$name';

  Future<bool> save(RunSession run) async {
    try {
      if (!await _ready()) return false;
      final tmp = File(_path('${run.id}.json.tmp'));
      await tmp.writeAsString(jsonEncode(run.toJson()), flush: true);
      await tmp.rename(_path('${run.id}.json'));
      final runs = await list();
      await _writeIndex([
        RunSummary.of(run),
        for (final summary in runs)
          if (summary.id != run.id) summary,
      ]);
      return true;
    } catch (error) {
      debugPrint('RunStore.save failed: $error');
      return false;
    }
  }

  Future<RunSession?> load(String id) async {
    if (!await _ready()) return null;
    final file = File(_path('$id.json'));
    if (!file.existsSync()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      return RunSession.fromJson((decoded as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<List<RunSummary>> list() async {
    if (!await _ready()) return const <RunSummary>[];
    final index = File(_path(_indexName));
    if (index.existsSync()) {
      try {
        final decoded = (jsonDecode(index.readAsStringSync()) as Map).cast<String, dynamic>();
        if (decoded['v'] != _indexVersion) return await rebuildIndex();
        final runs = decoded['runs'] as List;
        return [for (final run in runs) RunSummary.fromJson((run as Map).cast<String, dynamic>())];
      } catch (_) {}
    }
    return rebuildIndex();
  }

  Future<bool> delete(String id) async {
    try {
      if (!await _ready()) return false;
      final file = File(_path('$id.json'));
      if (file.existsSync()) file.deleteSync();
      final runs = await list();
      await _writeIndex([
        for (final summary in runs)
          if (summary.id != id) summary,
      ]);
      return true;
    } catch (error) {
      debugPrint('RunStore.delete failed: $error');
      return false;
    }
  }

  Future<bool> keepOnly(Set<String> ids) async {
    try {
      if (!await _ready()) return false;
      for (final entry in _dir!.listSync()) {
        if (entry is! File) continue;
        final name = entry.uri.pathSegments.last;
        if (!name.endsWith('.json')) continue;
        if (name == _indexName || name == _checkpointName) continue;
        final id = name.substring(0, name.length - 5);
        if (ids.contains(id)) continue;
        if (_decodes(entry)) {
          entry.deleteSync();
        } else {
          // Never destroy bytes we cannot read: a file this build cannot
          // decode may be a legacy format a future build can salvage.
          // Quarantine keeps the bytes on disk, out of the index (the name
          // no longer ends in .json, so rebuilds skip it).
          entry.renameSync(_quarantinePath(entry.path));
        }
      }
      return true;
    } catch (error) {
      debugPrint('RunStore.keepOnly failed: $error');
      return false;
    }
  }

  bool _decodes(File file) {
    try {
      RunSession.fromJson((jsonDecode(file.readAsStringSync()) as Map).cast<String, dynamic>());
      return true;
    } catch (_) {
      return false;
    }
  }

  String _quarantinePath(String path) {
    var candidate = '$path.quarantine';
    var n = 1;
    while (File(candidate).existsSync()) {
      candidate = '$path.quarantine-${n++}';
    }
    return candidate;
  }

  Future<bool> clear({bool checkpoint = false}) async {
    try {
      if (!await _ready()) return false;
      for (final entry in _dir!.listSync()) {
        if (entry is! File) continue;
        final name = entry.uri.pathSegments.last;
        if (!name.endsWith('.json')) continue;
        if (name == _checkpointName && !checkpoint) continue;
        entry.deleteSync();
      }
      return true;
    } catch (error) {
      debugPrint('RunStore.clear failed: $error');
      return false;
    }
  }

  Future<List<RunSummary>> rebuildIndex() async {
    if (!await _ready()) return const <RunSummary>[];
    final summaries = <RunSummary>[];
    for (final entry in _dir!.listSync()) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      if (!name.endsWith('.json') || name == _indexName || name == _checkpointName) continue;
      try {
        final decoded = jsonDecode(entry.readAsStringSync());
        summaries.add(RunSummary.of(
          RunSession.fromJson((decoded as Map).cast<String, dynamic>()),
        ));
      } catch (_) {}
    }
    summaries.sort((a, b) => b.start.compareTo(a.start));
    await _writeIndex(summaries);
    return summaries;
  }

  Future<void> _writeIndex(List<RunSummary> runs) async {
    runs.sort((a, b) => b.start.compareTo(a.start));
    final tmp = File(_path('$_indexName.tmp'));
    await tmp.writeAsString(
      jsonEncode({
        'v': _indexVersion,
        'runs': [for (final run in runs) run.toJson()],
      }),
      flush: true,
    );
    await tmp.rename(_path(_indexName));
  }

  static const _checkpointName = 'checkpoint.json';

  Future<void> saveCheckpoint(Map<String, dynamic> checkpoint) async {
    if (!await _ready()) return;
    final tmp = File(_path('$_checkpointName.tmp'));
    await tmp.writeAsString(jsonEncode(checkpoint), flush: true);
    await tmp.rename(_path(_checkpointName));
  }

  Future<Map<String, dynamic>?> readCheckpoint() async {
    if (!await _ready()) return null;
    final file = File(_path(_checkpointName));
    if (!file.existsSync()) return null;
    try {
      return (jsonDecode(await file.readAsString()) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCheckpoint() async {
    if (!await _ready()) return;
    final file = File(_path(_checkpointName));
    if (file.existsSync()) file.deleteSync();
  }
}
