import '../model/run_session.dart';

class ZoneModel {
  const ZoneModel({required this.maxHr, required this.restingHr});

  static const int zoneCount = 5;
  static const List<double> _cuts = [0.5, 0.6, 0.7, 0.8, 0.9];

  final int maxHr;
  final int restingHr;

  int get reserve => maxHr - restingHr;

  List<int> get bounds {
    if (reserve <= 0) return List<int>.filled(zoneCount, restingHr);
    return [for (final cut in _cuts) (restingHr + reserve * cut).round()];
  }

  int zoneFor(int bpm) {
    final edges = bounds;
    for (var zone = zoneCount; zone >= 2; zone--) {
      if (bpm >= edges[zone - 1]) return zone;
    }
    return 1;
  }

  int upperFor(int zone) => zone >= zoneCount ? maxHr : bounds[zone];

  List<int> zoneTime(List<HrSample> samples) {
    final seconds = List<double>.filled(zoneCount, 0);
    for (var i = 0; i < samples.length - 1; i++) {
      final secondsHere = (samples[i + 1].ms - samples[i].ms) / 1000;
      if (secondsHere <= 0 || secondsHere > 10) continue;
      seconds[zoneFor(samples[i].bpm) - 1] += secondsHere;
    }
    return [for (final value in seconds) value.round()];
  }
}

class TargetBand {
  const TargetBand({required this.lowBpm, required this.highBpm});

  final int lowBpm;
  final int highBpm;
}

const Map<RunType, int> defaultZoneByType = {
  RunType.base: 2,
  RunType.threshold: 4,
  RunType.vo2max: 5,
  RunType.anaerobic: 5,
  RunType.sprint: 5,
  RunType.free: 0,
};

TargetBand? bandFor(RunType type, ZoneModel model, {Map<RunType, int> overrides = const {}}) {
  final zone = overrides[type] ?? defaultZoneByType[type] ?? 0;
  if (zone < 1 || zone > ZoneModel.zoneCount) return null;
  // upperFor is the next zone's lower bound, and zoneFor assigns that bpm to
  // the next zone — so the band's inclusive top is one below it (zone 5
  // keeps maxHr, which zoneFor still classifies as zone 5).
  final high = zone >= ZoneModel.zoneCount ? model.maxHr : model.upperFor(zone) - 1;
  return TargetBand(lowBpm: model.bounds[zone - 1], highBpm: high);
}

int defaultMaxHr(int age) => (220 - age).clamp(120, 210);

List<int> zoneTimeOf(RunSession run, ZoneModel model) {
  final stored = run.zoneSec;
  if (stored.length == ZoneModel.zoneCount && stored.any((value) => value > 0)) return stored;
  return model.zoneTime(run.hr);
}

int? averageHrIn(List<HrSample> samples, int startMs, int durSec) {
  final end = startMs + durSec * 1000;
  var sum = 0;
  var count = 0;
  for (final sample in samples) {
    if (sample.ms < startMs || sample.ms >= end) continue;
    sum += sample.bpm;
    count++;
  }
  return count == 0 ? null : (sum / count).round();
}
