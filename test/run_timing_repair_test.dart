import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/migration/timing_repair.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  RunSession run({required List<GeoPoint> route, required int moving, int elapsed = 0}) => RunSession(
        id: 'r',
        start: DateTime.utc(2026, 11, 20, 7),
        end: DateTime.utc(2026, 11, 20, 9),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Bloated',
        elapsedSec: elapsed == 0 ? moving : elapsed,
        movingSec: moving,
        distanceM: 1000,
        source: RunSource.gps,
        route: route,
      );

  test('a bloated run is repaired from its active route time and splits scale', () {
    final pts = [
      for (var i = 0; i <= 150; i++) GeoPoint(51.5 + i * 0.00001, -0.12, 10, i * 1000),
      for (var i = 151; i <= 300; i++)
        GeoPoint(51.5 + i * 0.00001, -0.12, 10, 7200 * 1000 + i * 1000),
    ];
    final repaired = repairRunTiming(run(
      route: pts,
      moving: 7500,
      elapsed: 7800,
    ))!;
    expect(repaired.movingSec, 299);
    expect(repaired.elapsedSec, 599);
    expect(repaired.splits, isEmpty);
  });

  test('a plausible run is left untouched', () {
    final pts = [
      for (var i = 0; i <= 300; i++) GeoPoint(51.5 + i * 0.00001, -0.12, 10, i * 1000),
    ];
    final original = run(route: pts, moving: 300);
    expect(repairRunTiming(original), isNull);
  });

  test('a run without route points is left untouched', () {
    expect(repairRunTiming(run(route: const [], moving: 99999)), isNull);
  });

  test('a sparse route with a dead pre-run gap repairs stored time and first split', () {
    final start = DateTime.utc(2026, 11, 20, 17, 34, 2);
    final first = start.add(const Duration(hours: 5, minutes: 6, seconds: 45));
    final last = start.add(const Duration(hours: 5, minutes: 48, seconds: 45));
    final pts = [
      for (var i = 0; i <= 10; i++) GeoPoint(51.5 + i * 0.001, -0.12, 70, first.millisecondsSinceEpoch + i * 122000),
      GeoPoint(51.512, -0.12, 74, last.millisecondsSinceEpoch),
    ];
    final original = RunSession(
      id: 'sparse',
      start: start,
      end: start.add(const Duration(hours: 5, minutes: 50, seconds: 26)),
      sport: RunSport.run,
      type: RunType.free,
      name: '',
      elapsedSec: 21027,
      movingSec: 21027,
      distanceM: 5566.5,
      source: RunSource.gps,
      route: pts,
      splits: [
        RunSplit(startMs: start.millisecondsSinceEpoch, distM: 1000, durSec: 18738),
        RunSplit(startMs: first.millisecondsSinceEpoch + 332000, distM: 1000, durSec: 367),
        RunSplit(startMs: first.millisecondsSinceEpoch + 699000, distM: 1000, durSec: 489),
        RunSplit(startMs: first.millisecondsSinceEpoch + 1188000, distM: 1000, durSec: 1088),
        RunSplit(startMs: first.millisecondsSinceEpoch + 2276000, distM: 1000, durSec: 0),
      ],
    );
    final repaired = repairRunTiming(original)!;
    expect(repaired.movingSec, 2622);
    expect(repaired.elapsedSec, 2622);
    expect(repaired.splits.first.durSec, 333);
    expect(repaired.splits[1].durSec, 367);
    expect(repaired.splits[2].durSec, 489);
    expect(repaired.splits[3].durSec, 1088);
    expect(repaired.splits.last.durSec, 244);
  });

  test('a route whose first point comes hours after start also repairs', () {
    final start = DateTime.utc(2026, 11, 15, 17, 15, 50);
    final first = start.add(const Duration(hours: 4, minutes: 0, seconds: 50));
    final last = start.add(const Duration(hours: 4, minutes: 42, seconds: 25));
    final pts = [
      GeoPoint(51.5, -0.12, 70, first.millisecondsSinceEpoch),
      for (var i = 1; i <= 8; i++)
        GeoPoint(51.5 + i * 0.001, -0.12, 70, first.millisecondsSinceEpoch + i * 180000),
      GeoPoint(51.509, -0.12, 70, last.millisecondsSinceEpoch),
    ];
    final original = RunSession(
      id: 'late-first',
      start: start,
      end: start.add(const Duration(hours: 4, minutes: 42, seconds: 25)),
      sport: RunSport.run,
      type: RunType.free,
      name: '',
      elapsedSec: 16945,
      movingSec: 16945,
      distanceM: 4877.5,
      source: RunSource.gps,
      route: pts,
      splits: [
        RunSplit(startMs: start.millisecondsSinceEpoch, distM: 1000, durSec: 15050),
        RunSplit(startMs: first.millisecondsSinceEpoch + 590000, distM: 1000, durSec: 367),
        RunSplit(startMs: first.millisecondsSinceEpoch + 957000, distM: 1000, durSec: 489),
        RunSplit(startMs: first.millisecondsSinceEpoch + 1446000, distM: 1000, durSec: 1037),
      ],
    );
    final repaired = repairRunTiming(original)!;
    expect(repaired.movingSec, 2495);
    expect(repaired.elapsedSec, 2495);
    expect(repaired.splits.first.durSec, 600);
    expect(repaired.splits.last.durSec, 1037);
  });
}
