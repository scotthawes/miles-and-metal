import 'dart:math' as math;

import '../model/run_session.dart';
import '../store/run_store.dart';

const double riegelExponent = 1.06;
const double mileMeters = 1609.344;
const int _minPaceSecPerKm = 120;
const int _maxPaceSecPerKm = 1500;
const int _minBasisMeters = 1000;
const int _basisWindowDays = 90;
final RegExp _digitsOnly = RegExp(r'^\d+$');

enum RaceDistance {
  fiveK(5000),
  tenK(10000),
  halfMarathon(21097.5),
  marathon(42195);

  const RaceDistance(this.meters);

  final double meters;
}

class GoalPace {
  const GoalPace({required this.secPerKm, required this.secPerMile});

  final int secPerKm;
  final int secPerMile;
}

class RacePrediction {
  const RacePrediction({
    required this.distance,
    required this.predictedSec,
    required this.lowSec,
    required this.highSec,
    required this.basisDistanceM,
    required this.basisTimeSec,
    required this.basisStart,
  });

  final RaceDistance distance;
  final int predictedSec;
  final int lowSec;
  final int highSec;
  final double basisDistanceM;
  final int basisTimeSec;
  final DateTime basisStart;
}

int? riegelTimeSec({required double fromDistanceM, required int fromTimeSec, required double toDistanceM}) {
  if (fromDistanceM <= 0 || toDistanceM <= 0 || fromTimeSec <= 0) return null;
  return (fromTimeSec * math.pow(toDistanceM / fromDistanceM, riegelExponent)).round();
}

GoalPace? goalPaceFor({required double distanceM, required int targetTimeSec}) {
  if (distanceM <= 0 || targetTimeSec <= 0) return null;
  return GoalPace(
    secPerKm: (targetTimeSec / (distanceM / 1000)).round(),
    secPerMile: (targetTimeSec / (distanceM / mileMeters)).round(),
  );
}

int? parseGoalTimeSec(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length > 3) return null;
  final values = <int>[];
  for (final part in parts) {
    if (!_digitsOnly.hasMatch(part)) return null;
    try {
      values.add(int.parse(part));
    } on FormatException {
      return null;
    }
  }
  if (values.length == 1) return values.single;
  if (values.length == 2) {
    if (values[1] >= 60) return null;
    return values[0] * 60 + values[1];
  }
  if (values[1] >= 60 || values[2] >= 60) return null;
  return values[0] * 3600 + values[1] * 60 + values[2];
}

bool _isBasisRun(RunSummary run) {
  if (run.sport != RunSport.run) return false;
  if (run.distanceM < _minBasisMeters || run.movingSec <= 0) return false;
  final paceSecPerKm = run.movingSec / (run.distanceM / 1000);
  return paceSecPerKm >= _minPaceSecPerKm && paceSecPerKm <= _maxPaceSecPerKm;
}

double _distanceScore(RunSummary run, RaceDistance target) => math.log(run.distanceM / target.meters).abs();

RunSummary _basisFor(List<RunSummary> runs, RaceDistance target) {
  var best = runs.first;
  var bestScore = _distanceScore(best, target);
  for (final run in runs.skip(1)) {
    final score = _distanceScore(run, target);
    if (score < bestScore - 1e-9) {
      best = run;
      bestScore = score;
      continue;
    }
    if (score > bestScore + 1e-9) continue;
    final pace = run.movingSec / (run.distanceM / 1000);
    final bestPace = best.movingSec / (best.distanceM / 1000);
    if (pace < bestPace || (pace == bestPace && run.start.isAfter(best.start))) {
      best = run;
      bestScore = score;
    }
  }
  return best;
}

RacePrediction _predict(RunSummary basis, RaceDistance target) {
  final predicted = riegelTimeSec(
    fromDistanceM: basis.distanceM,
    fromTimeSec: basis.movingSec,
    toDistanceM: target.meters,
  )!;
  final ratio = math.max(basis.distanceM / target.meters, target.meters / basis.distanceM);
  final doublings = math.log(ratio) / math.log(2);
  final share = math.min(0.20, math.max(0.02, 0.02 + 0.03 * doublings));
  var low = (predicted * (1 - share)).round();
  var high = (predicted * (1 + share)).round();
  if (low >= predicted) low = predicted - 1;
  if (high <= predicted) high = predicted + 1;
  return RacePrediction(
    distance: target,
    predictedSec: predicted,
    lowSec: low,
    highSec: high,
    basisDistanceM: basis.distanceM,
    basisTimeSec: basis.movingSec,
    basisStart: basis.start,
  );
}

List<RunSummary> _basisRuns(List<RunSummary> runs, DateTime? reference) {
  final eligible = [
    for (final run in runs)
      if (_isBasisRun(run)) run,
  ];
  if (eligible.isEmpty) return const [];
  var latest = eligible.first.start;
  for (final run in eligible.skip(1)) {
    if (run.start.isAfter(latest)) latest = run.start;
  }
  final ref = reference ?? latest;
  final windowStart = ref.subtract(const Duration(days: _basisWindowDays));
  return [
    for (final run in eligible)
      if (!run.start.isAfter(ref) && !run.start.isBefore(windowStart)) run,
  ];
}

RacePrediction? predictRace(List<RunSummary> runs, RaceDistance target, {DateTime? reference}) {
  final basisRuns = _basisRuns(runs, reference);
  if (basisRuns.isEmpty) return null;
  return _predict(_basisFor(basisRuns, target), target);
}

List<RacePrediction> predictRaces(List<RunSummary> runs, {DateTime? reference}) {
  final basisRuns = _basisRuns(runs, reference);
  if (basisRuns.isEmpty) return const [];
  return [for (final target in RaceDistance.values) _predict(_basisFor(basisRuns, target), target)];
}
