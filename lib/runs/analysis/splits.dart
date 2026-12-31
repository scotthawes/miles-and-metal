import '../model/run_session.dart';

class SplitBuilder {
  SplitBuilder({
    required this.startMs,
    this.splitM = 1000,
    int? lastMs,
    double splitStartM = 0,
    int gapMs = 0,
  })  : _lastMs = lastMs ?? startMs,
        _splitStartM = splitStartM,
        _gapMs = gapMs;

  final int startMs;
  final double splitM;

  final List<RunSplit> splits = [];

  int _lastMs;
  double _splitStartM = 0;
  int _gapMs;

  int get lastMs => _lastMs;

  double get splitStartM => _splitStartM;

  /// Gap time that belongs to the open split and must not count as duration.
  int get pendingGapMs => _gapMs;

  void addGap(int ms) {
    if (ms > 0) _gapMs += ms;
  }

  void add({required double totalM, required int ms}) {
    final closing = ((totalM - _splitStartM) / splitM).floor();
    if (closing < 1) return;
    if (closing == 1) {
      final elapsed = ms - _lastMs - _gapMs;
      splits.add(RunSplit(
        startMs: _lastMs,
        distM: splitM.round(),
        durSec: (elapsed < 0 ? 0 : (elapsed / 1000).round()),
      ));
      _lastMs = ms;
      _gapMs = 0;
      _splitStartM += splitM;
      return;
    }
    // One fix closed several splits (after a GPS gap, or the first fix after
    // a restore). The boundaries fell inside this fix's interval at unknown
    // moments; interpolate them by distance covered rather than stamping
    // every closed split with the whole interval (which left splits 2..n at
    // 0 s). Gap time is assigned to the first closing split.
    final spanStartMs = _lastMs;
    final gapMs = _gapMs;
    final spanM = totalM - _splitStartM;
    final movingMs = ms - spanStartMs - gapMs;
    var movingBefore = 0;
    while (totalM - _splitStartM >= splitM) {
      final movingAtBoundary = (movingMs * ((_splitStartM - (totalM - spanM)) + splitM) / spanM).round();
      final startMoving = movingBefore;
      splits.add(RunSplit(
        startMs: spanStartMs + (movingBefore == 0 ? 0 : gapMs + startMoving),
        distM: splitM.round(),
        durSec: ((movingAtBoundary - startMoving) < 0 ? 0 : ((movingAtBoundary - startMoving) / 1000).round()),
      ));
      movingBefore = movingAtBoundary;
      _splitStartM += splitM;
    }
    _lastMs = ms;
    _gapMs = 0;
  }

  RunSplit? partial({required double totalM, required int ms}) {
    final byDistance = totalM - _splitStartM;
    if (byDistance <= 0) return null;
    final elapsed = ms - _lastMs - _gapMs;
    return RunSplit(
      startMs: _lastMs,
      distM: byDistance.round(),
      durSec: (elapsed < 0 ? 0 : (elapsed / 1000).round()),
    );
  }
}
