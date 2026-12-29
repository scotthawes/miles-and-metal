class AutoPause {
  AutoPause({this.thresholdMps = 0.5, this.holdMs = 5000});

  final double thresholdMps;
  final int holdMs;

  bool paused = false;

  int? _belowSince;
  int? _aboveSince;

  bool update(double? speedMps, int ms) {
    if (speedMps == null) {
      _belowSince = null;
      _aboveSince = null;
      if (!paused) return false;
      paused = false;
      return true;
    }

    if (!paused) {
      if (speedMps >= thresholdMps) {
        _belowSince = null;
        return false;
      }
      _belowSince ??= ms;
      if (ms - _belowSince! >= holdMs) {
        paused = true;
        _belowSince = null;
        return true;
      }
      return false;
    }

    if (speedMps < thresholdMps) {
      _aboveSince = null;
      return false;
    }
    _aboveSince ??= ms;
    if (ms - _aboveSince! >= holdMs) {
      paused = false;
      _aboveSince = null;
      return true;
    }
    return false;
  }
}
