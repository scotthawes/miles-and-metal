import '../analysis/zones.dart';
import '../model/run_session.dart';

class HrTracker {
  HrTracker({this.minBpm = 30, this.maxBpm = 240, this.gapMs = 10000});

  final int minBpm;
  final int maxBpm;
  final int gapMs;

  final List<HrSample> _samples = [];

  List<HrSample> get samples => List.unmodifiable(_samples);

  bool get isEmpty => _samples.isEmpty;

  int? get avgHr => summarise(_samples).avg;

  int? get maxHr => summarise(_samples).max;

  int get gaps {
    var count = 0;
    for (var i = 1; i < _samples.length; i++) {
      if (_samples[i].ms - _samples[i - 1].ms > gapMs) count++;
    }
    return count;
  }

  List<int> zoneTime(ZoneModel model) => model.zoneTime(_samples);

  List<HrSample> between(int fromMs, int toMs) => [
    for (final sample in _samples)
      if (sample.ms >= fromMs && sample.ms <= toMs) sample,
  ];

  void add(HrSample sample) {
    if (sample.bpm < minBpm || sample.bpm > maxBpm) return;
    if (_samples.isNotEmpty && sample.ms <= _samples.last.ms) return;
    _samples.add(sample);
  }

  void addAll(Iterable<HrSample> samples) {
    for (final sample in samples) {
      add(sample);
    }
  }

  void clear() => _samples.clear();

  static ({int? avg, int? max}) summarise(Iterable<HrSample> samples) {
    var count = 0;
    var total = 0;
    int? max;
    for (final sample in samples) {
      if (sample.bpm <= 0) continue;
      count++;
      total += sample.bpm;
      if (max == null || sample.bpm > max) max = sample.bpm;
    }
    if (count == 0) return (avg: null, max: null);
    return (avg: (total / count).round(), max: max);
  }
}
