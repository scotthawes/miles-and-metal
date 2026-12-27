import 'dart:math' as math;

import '../model/run_session.dart';

/// Repairs runs saved before the restore-gap fix: a live run left overnight
/// could bake the dead time into moving/elapsed time and the split that
/// crossed the gap. Derived only from the recorded route timestamps, and only
/// when the stored pace is impossible while the active route pace is plausible.
RunSession? repairRunTiming(RunSession run) {
  if (run.source != RunSource.gps || run.route.length < 2 || run.distanceM < 250 || run.movingSec <= 0) {
    return null;
  }
  final points = [...run.route]..sort((a, b) => a.ms.compareTo(b.ms));
  var activeMs = 0;
  for (var i = 1; i < points.length; i++) {
    final dt = points[i].ms - points[i - 1].ms;
    if (dt > 0 && dt <= 15000) activeMs += dt;
  }
  final activeSec = (activeMs / 1000).round();
  if (activeSec < 30) return null;
  final km = run.distanceM / 1000;
  final oldPace = run.movingSec / km;
  final routePace = activeSec / km;
  final maxPace = run.sport == RunSport.ride ? 1200.0 : 900.0;
  final minPace = run.sport == RunSport.ride ? 60.0 : 120.0;
  if (oldPace <= maxPace || routePace > maxPace || routePace < minPace) return null;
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
  final elapsed = run.elapsedSec <= run.movingSec * 2
      ? activeSec + pause
      : activeSec;
  return run.withTiming(
    elapsedSec: math.max(activeSec, elapsed),
    movingSec: activeSec,
    splits: splits,
  );
}
