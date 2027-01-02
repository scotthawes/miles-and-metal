import '../model/run_session.dart';
import '../recorder/distance.dart';

enum BestEffortDistance {
  oneKilometre(1000),
  oneMile(1609.344),
  fiveKilometres(5000),
  tenKilometres(10000),
  halfMarathon(21097.5),
  marathon(42195);

  const BestEffortDistance(this.metres);

  final double metres;
}

const double _minPaceSecPerKm = 120;

class BestEffort {
  const BestEffort({
    required this.distance,
    required this.durationSec,
    required this.startM,
    required this.runId,
    required this.runStart,
  });

  final BestEffortDistance distance;
  final double durationSec;
  final double startM;
  final String runId;
  final DateTime runStart;

  Map<String, dynamic> toJson() => {
        'd': distance.name,
        'sec': durationSec,
        'startM': startM,
      };

  static BestEffort? tryFromJson(Object? raw, {required String runId, required DateTime runStart}) {
    if (raw is! Map) return null;
    BestEffortDistance? distance;
    for (final value in BestEffortDistance.values) {
      if (value.name == raw['d']) distance = value;
    }
    final sec = raw['sec'];
    final startM = raw['startM'];
    if (distance == null || sec is! num || startM is! num || sec <= 0 || startM < 0) return null;
    return BestEffort(
      distance: distance,
      durationSec: sec.toDouble(),
      startM: startM.toDouble(),
      runId: runId,
      runStart: runStart,
    );
  }
}

int compareBestEfforts(BestEffort a, BestEffort b) {
  final diff = a.durationSec - b.durationSec;
  if (diff.abs() > 0.000001) return diff < 0 ? -1 : 1;
  final byStart = a.runStart.compareTo(b.runStart);
  if (byStart != 0) return byStart;
  return a.runId.compareTo(b.runId);
}

class _Track {
  _Track(this.metres, this.seconds);

  final List<double> metres;
  final List<double> seconds;

  double get totalM => metres.last;

  double timeAt(double targetM) {
    if (targetM <= 0) return seconds.first;
    if (targetM >= totalM) return seconds.last;
    var lo = 0;
    var hi = metres.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (metres[mid] <= targetM) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final spanM = metres[lo + 1] - metres[lo];
    if (spanM <= 0) return seconds[lo + 1];
    final fraction = (targetM - metres[lo]) / spanM;
    return seconds[lo] + (seconds[lo + 1] - seconds[lo]) * fraction;
  }
}

_Track? _splitsTrack(RunSession run) {
  final metres = <double>[0];
  final seconds = <double>[0];
  var totalM = 0.0;
  var totalSec = 0.0;
  for (final split in run.splits) {
    if (split.distM <= 0 || split.durSec <= 0) continue;
    totalM += split.distM;
    totalSec += split.durSec;
    metres.add(totalM);
    seconds.add(totalSec);
  }
  if (metres.length < 2) return null;
  final remainderM = run.distanceM - totalM;
  final remainderSec = run.movingSec - totalSec;
  if (remainderM > 1 && remainderSec > 0 && remainderSec >= remainderM / 1000 * _minPaceSecPerKm) {
    metres.add(run.distanceM);
    seconds.add(run.movingSec.toDouble());
  }
  return _Track(metres, seconds);
}

_Track? _routeTrack(RunSession run) {
  if (run.route.length < 2) return null;
  final points = [...run.route]..sort((a, b) => a.ms.compareTo(b.ms));
  final metres = <double>[0];
  final seconds = <double>[0];
  var totalM = 0.0;
  var totalSec = 0.0;
  var pendingMs = 0;
  for (var i = 1; i < points.length; i++) {
    final dt = points[i].ms - points[i - 1].ms;
    if (dt > 0) pendingMs += dt;
    final step = haversineMeters(points[i - 1].lat, points[i - 1].lon, points[i].lat, points[i].lon);
    if (step <= 0) continue;
    totalM += step;
    totalSec += pendingMs / 1000;
    pendingMs = 0;
    metres.add(totalM);
    seconds.add(totalSec);
  }
  if (metres.length < 2) return null;
  if (run.distanceM > 0) {
    final scale = run.distanceM / totalM;
    if (scale < 0.9 || scale > 1.1) return null;
    for (var i = 1; i < metres.length; i++) {
      metres[i] *= scale;
    }
  }
  return _Track(metres, seconds);
}

BestEffort? _fastest(RunSession run, BestEffortDistance distance, _Track track) {
  final target = distance.metres;
  if (track.totalM < target) return null;
  final latestStart = track.totalM - target;
  final starts = <double>{0, latestStart};
  for (final boundary in track.metres) {
    if (boundary <= latestStart) starts.add(boundary);
    final shifted = boundary - target;
    if (shifted >= 0 && shifted <= latestStart) starts.add(shifted);
  }
  final ordered = starts.toList()..sort();
  BestEffort? best;
  for (final start in ordered) {
    final duration = track.timeAt(start + target) - track.timeAt(start);
    if (duration <= 0) continue;
    if (duration < target / 1000 * _minPaceSecPerKm) continue;
    final effort = BestEffort(
      distance: distance,
      durationSec: duration,
      startM: start,
      runId: run.id,
      runStart: run.start,
    );
    if (best == null || compareBestEfforts(effort, best) < 0) best = effort;
  }
  return best;
}

BestEffort? bestEffortInRun(RunSession run, BestEffortDistance distance) {
  if (run.sport != RunSport.run) return null;
  final splits = _splitsTrack(run);
  final fromSplits = splits == null ? null : _fastest(run, distance, splits);
  if (fromSplits != null) return fromSplits;
  final route = _routeTrack(run);
  return route == null ? null : _fastest(run, distance, route);
}

List<BestEffort> bestEffortsInRun(RunSession run) => [
      for (final distance in BestEffortDistance.values) ?bestEffortInRun(run, distance),
    ];

Map<BestEffortDistance, BestEffort> personalBestsInRuns(Iterable<RunSession> runs) {
  final bests = <BestEffortDistance, BestEffort>{};
  for (final run in runs) {
    for (final effort in bestEffortsInRun(run)) {
      final current = bests[effort.distance];
      if (current == null || compareBestEfforts(effort, current) < 0) {
        bests[effort.distance] = effort;
      }
    }
  }
  return bests;
}
