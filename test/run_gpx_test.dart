import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/export/gpx.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  RunSession run({String name = 'Morning loop', RunSport sport = RunSport.run}) => RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: sport,
        type: RunType.free,
        name: name,
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        route: [
          GeoPoint(51.5, -0.12, 10.4, DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch),
          GeoPoint(51.501, -0.119, null, DateTime.utc(2026, 11, 8, 8, 5).millisecondsSinceEpoch),
          GeoPoint(51.502, -0.118, 12.6, DateTime.utc(2026, 11, 8, 8, 10).millisecondsSinceEpoch),
        ],
      );

  test('a route becomes a gpx track with times and elevations', () {
    final gpx = runGpx(run());

    expect(gpx, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
    expect(gpx, contains('<gpx version="1.1"'));
    expect('<trkpt'.allMatches(gpx).length, 3);
    expect(gpx, contains('lat="51.5" lon="-0.12"'));
    expect(gpx, contains('<ele>10.4</ele>'));
    expect(gpx, contains('<time>2026-11-08T08:10:00.000Z</time>'));
    expect(gpx, contains('<type>running</type>'));
    expect(gpx, endsWith('</gpx>\n'));
  });

  test('a point without elevation has no ele element', () {
    final gpx = runGpx(run());
    final second = gpx.split('<trkpt')[2];

    expect(second, contains('<time>'));
    expect(second, isNot(contains('<ele>')));
  });

  test('a ride is typed as cycling and the name is escaped', () {
    final gpx = runGpx(run(name: 'A & B <fast>', sport: RunSport.ride));

    expect(gpx, contains('<type>cycling</type>'));
    expect(gpx, contains('A &amp; B &lt;fast&gt;'));
    expect(gpx, isNot(contains('A & B')));
  });
}
