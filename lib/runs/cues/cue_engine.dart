import '../model/run_session.dart';

enum Cue { split, tooFast, tooSlow }

class CueEngine {
  CueEngine({this.breachMs = 20000, this.cooldownMs = 60000});

  final int breachMs;
  final int cooldownMs;

  int? _outsideSince;
  int? _lastBandCueMs;
  final List<RunSplit> _announced = [];

  Cue? band({required int ms, required bool outside, required bool tooFast}) {
    if (!outside) {
      _outsideSince = null;
      return null;
    }
    _outsideSince ??= ms;
    if (ms - _outsideSince! < breachMs) return null;
    final last = _lastBandCueMs;
    if (last != null && ms - last < cooldownMs) return null;
    _lastBandCueMs = ms;
    return tooFast ? Cue.tooFast : Cue.tooSlow;
  }

  Cue? split({required RunSplit split}) {
    for (final announced in _announced) {
      if (announced.startMs == split.startMs && announced.distM == split.distM) return null;
    }
    _announced.add(split);
    return Cue.split;
  }

  void reset() {
    _outsideSince = null;
    _lastBandCueMs = null;
    _announced.clear();
  }
}
