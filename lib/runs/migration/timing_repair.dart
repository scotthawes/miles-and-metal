import 'dart:math' as math;

import '../model/run_session.dart';

/// Repairs runs saved before the restore-gap fix: a live run left overnight
/// could bake the dead time into moving/elapsed time and the split that
/// crossed the gap. Derived only from the recorded route timestamps, and only
/// when the stored pace is impossible while the corrected pace is plausible.
RunSession? repairRunTiming(RunSession run) {
  if (run.source != RunSource.gps || run.route.length < 2 || run.distanceM < 250 || run.movingSec <= 0) {
    return null;
  }
  final points = [...run.route]..sort((a, b) => a.ms.compareTo(b.ms));
  final km = run.distanceM / 1000;
  final oldPace = run.movingSec / km;
  final maxPace = run.sport == RunSport.ride ? 1200.0 : 900.0;
  final minPace = run.sport == RunSport.ride ? 60.0 : 120.0;
  if (oldPace <= maxPace) return null;

  // Sparse routes (old background sampling) still place the dead restore gap
  // between two timestamps: removing that one dominant gap leaves a plausible
  // pace and a route span that covers it.
  final gap = _dominantGap(run, points);
  if (gap != null) {
    final (gapStart, gapEnd) = gap;
    final gapSec = ((gapEnd - gapStart) / 1000).round();
    final activeSec = run.movingSec - gapSec;
    final routeSpanMs = points.last.ms - points.first.ms;
    final routeActiveSec =
        ((routeSpanMs - _overlapMs(points.first.ms, points.last.ms, gapStart, gapEnd)) / 1000).round();
    final activePace = activeSec / km;
    if (activeSec >= 30 &&
        routeActiveSec >= 30 &&
        activeSec < run.movingSec * 0.8 &&
        activePace <= maxPace &&
        activePace >= minPace &&
        activeSec >= routeActiveSec * 0.5 &&
        activeSec <= routeActiveSec * 1.5) {
      final pause = math.max(0, run.elapsedSec - run.movingSec);
      return run.withTiming(
        elapsedSec: activeSec + pause,
        movingSec: activeSec,
        splits: _repairSplits(run.splits, gapStart, gapEnd, points.last.ms),
      );
    }
  }

  // Dense routes: sum the short intervals directly.
  var activeMs = 0;
  for (var i = 1; i < points.length; i++) {
    final dt = points[i].ms - points[i - 1].ms;
    if (dt > 0 && dt <= 15000) activeMs += dt;
  }
  final activeSec = (activeMs / 1000).round();
  if (activeSec < 30) return null;
  final routePace = activeSec / km;
  if (routePace > maxPace || routePace < minPace) return null;
  if (activeSec >= run.movingSec * 0.8) return null;

  final scale = activeSec / run.movingSec;
  final splits = [
    for (final split in run.splits)
      RunSplit(
        startMs: split.startMs,
        distM: split.distM,
        durSec: math.max(1, (split.durSec * scale).round()),
      ),
  ];
  final pause = run.elapsedSec > run.movingSec ? run.elapsedSec - run.movingSec : 0;
  final elapsed = run.elapsedSec <= run.movingSec * 2 ? activeSec + pause : activeSec;
  return run.withTiming(
    elapsedSec: math.max(activeSec, elapsed),
    movingSec: activeSec,
    splits: splits,
  );
}

/// The one dead-time hole (>= 30 min) between the run's start, its route
/// points and its end. Normal slow stretches stay below this.
(int, int)? _dominantGap(RunSession run, List<GeoPoint> points) {
  final startMs = run.start.millisecondsSinceEpoch;
  final endMs = run.end.millisecondsSinceEpoch;
  final timeline = <int>[];
  if (startMs < points.first.ms) timeline.add(startMs);
  timeline.addAll(points.map((point) => point.ms));
  if (endMs > points.last.ms) timeline.add(endMs);
  int? bestStart;
  int? bestEnd;
  var best = 0;
  for (var i = 1; i < timeline.length; i++) {
    final dt = timeline[i] - timeline[i - 1];
    if (dt >= const Duration(minutes: 30).inMilliseconds && dt > best) {
      best = dt;
      bestStart = timeline[i - 1];
      bestEnd = timeline[i];
    }
  }
  if (bestStart == null || bestEnd == null) return null;
  return (bestStart, bestEnd);
}

int _overlapMs(int aStart, int aEnd, int bStart, int bEnd) {
  final start = math.max(aStart, bStart);
  final end = math.min(aEnd, bEnd);
  return end > start ? end - start : 0;
}

List<RunSplit> _repairSplits(List<RunSplit> splits, int gapStart, int gapEnd, int lastRouteMs) {
  final repaired = <RunSplit>[];
  for (final split in splits) {
    var dur = split.durSec;
    if (dur > 0) {
      final overlap = _overlapMs(split.startMs, split.startMs + dur * 1000, gapStart, gapEnd);
      dur = math.max(0, dur - (overlap / 1000).round());
    }
    repaired.add(RunSplit(startMs: split.startMs, distM: split.distM, durSec: dur));
  }
  if (repaired.isNotEmpty && repaired.last.durSec <= 0) {
    final last = repaired.last;
    var inferred = ((lastRouteMs - last.startMs) / 1000).round();
    if (inferred > 0) {
      inferred -= (_overlapMs(last.startMs, last.startMs + inferred * 1000, gapStart, gapEnd) / 1000).round();
    }
    if (inferred > 0) {
      repaired[repaired.length - 1] = RunSplit(startMs: last.startMs, distM: last.distM, durSec: inferred);
    }
  }
  return repaired;
}
