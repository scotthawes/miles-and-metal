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
}
