import '../model/run_session.dart';

class CadenceTracker {
  CadenceTracker({this.minSpm = 1, this.maxSpm = 300});

  final int minSpm;
  final int maxSpm;

  final List<CadenceSample> _samples = [];

  List<CadenceSample> get samples => List.unmodifiable(_samples);

  bool get isEmpty => _samples.isEmpty;

  int? get avgCadence => summarise(_samples).avg;

  int? get maxCadence => summarise(_samples).max;

  bool accepts(int spm) => spm >= minSpm && spm <= maxSpm;

  List<CadenceSample> between(int fromMs, int toMs) => [
        for (final sample in _samples)
          if (sample.ms >= fromMs && sample.ms <= toMs) sample,
      ];

  void add(CadenceSample sample) {
    if (!accepts(sample.spm)) return;
    if (_samples.isNotEmpty && sample.ms <= _samples.last.ms) return;
    _samples.add(sample);
  }

  void addAll(Iterable<CadenceSample> samples) {
    for (final sample in samples) {
      add(sample);
    }
  }

  void clear() => _samples.clear();

  static ({int? avg, int? max}) summarise(Iterable<CadenceSample> samples) {
    var count = 0;
    var total = 0;
    int? max;
    for (final sample in samples) {
      if (sample.spm <= 0 || sample.spm > 300) continue;
      count++;
      total += sample.spm;
      if (max == null || sample.spm > max) max = sample.spm;
    }
    if (count == 0) return (avg: null, max: null);
    return (avg: (total / count).round(), max: max);
  }
}

int? parseCadence(String raw) {
  final value = int.tryParse(raw.trim());
  if (value == null || value < 1 || value > 300) return null;
  return value;
}

int? averageCadenceIn(List<CadenceSample> samples, int startMs, int durSec) {
  final end = startMs + durSec * 1000;
  var sum = 0;
  var count = 0;
  for (final sample in samples) {
    if (sample.ms < startMs || sample.ms >= end) continue;
    sum += sample.spm;
    count++;
  }
  return count == 0 ? null : (sum / count).round();
}
