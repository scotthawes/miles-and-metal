import '../model/run_session.dart';
import '../store/run_store.dart';

class ShoeMileage {
  const ShoeMileage({this.distanceM = 0, this.runs = 0, this.lastRun});

  final double distanceM;
  final int runs;
  final DateTime? lastRun;
}

ShoeMileage shoeMileageFor(String shoeId, Iterable<RunSummary> runs) {
  var distanceM = 0.0;
  var count = 0;
  DateTime? last;
  for (final run in runs) {
    if (run.shoeId != shoeId || run.sport != RunSport.run) continue;
    if (run.distanceM <= 0) continue;
    distanceM += run.distanceM;
    count++;
    if (last == null || run.start.isAfter(last)) last = run.start;
  }
  return ShoeMileage(distanceM: distanceM, runs: count, lastRun: last);
}

Map<String, ShoeMileage> shoeMileageById(Iterable<RunSummary> runs) {
  final totals = <String, ShoeMileage>{};
  for (final run in runs) {
    final shoeId = run.shoeId;
    if (shoeId == null ||
        shoeId.isEmpty ||
        run.sport != RunSport.run ||
        run.distanceM <= 0)
      continue;
    final current = totals[shoeId] ?? const ShoeMileage();
    totals[shoeId] = ShoeMileage(
      distanceM: current.distanceM + run.distanceM,
      runs: current.runs + 1,
      lastRun: current.lastRun == null || run.start.isAfter(current.lastRun!)
          ? run.start
          : current.lastRun,
    );
  }
  return totals;
}
