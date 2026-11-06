import '../model/run_session.dart';

class SplitBuilder {
  SplitBuilder({required this.startMs, this.splitM = 1000, int? lastMs, double splitStartM = 0})
      : _lastMs = lastMs ?? startMs,
        _splitStartM = splitStartM;

  final int startMs;
  final double splitM;

  final List<RunSplit> splits = [];

  int _lastMs;
  double _splitStartM = 0;

  int get lastMs => _lastMs;

  double get splitStartM => _splitStartM;

  void add({required double totalM, required int ms}) {
    while (totalM - _splitStartM >= splitM) {
      splits.add(RunSplit(
        startMs: _lastMs,
        distM: splitM.round(),
        durSec: ((ms - _lastMs) / 1000).round(),
      ));
      _lastMs = ms;
      _splitStartM += splitM;
    }
  }

  RunSplit? partial({required double totalM, required int ms}) {
    final byDistance = totalM - _splitStartM;
    if (byDistance <= 0) return null;
    return RunSplit(
      startMs: _lastMs,
      distM: byDistance.round(),
      durSec: ((ms - _lastMs) / 1000).round(),
    );
  }
}
