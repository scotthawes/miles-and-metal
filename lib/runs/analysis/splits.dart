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
    while (totalM - _splitStartM >= splitM) {
      final elapsed = ms - _lastMs - _gapMs;
      splits.add(RunSplit(
        startMs: _lastMs,
        distM: splitM.round(),
        durSec: (elapsed < 0 ? 0 : (elapsed / 1000).round()),
      ));
      _lastMs = ms;
      _gapMs = 0;
      _splitStartM += splitM;
    }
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
