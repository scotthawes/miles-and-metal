import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/export/gpx.dart';
import 'package:gymmane/runs/export/run_export.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  RunSession run({
    String name = 'Morning loop',
    RunSport sport = RunSport.run,
    List<HrSample> hr = const [],
  }) => RunSession(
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
    hr: hr,
  );

  test('a route becomes a gpx track with times and elevations', () {
    final gpx = runGpx(run());

    expect(gpx, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
    expect(gpx, contains('<gpx version="1.1"'));
    expect('<trkpt'.allMatches(gpx).length, 3);
    expect(gpx, contains('lat="51.5000000" lon="-0.1200000"'));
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

  test('an unnamed run still has a track name', () {
    expect(runGpx(run(name: '')), contains('<name>Soleus</name>'));
    expect(runGpx(run(name: '')), contains('creator="Soleus"'));
  });

  test('a tiny coordinate is written as a decimal, not an exponent', () {
    final tiny = RunSession(
      id: 'tiny',
      start: DateTime.utc(2026, 11, 8, 8),
      end: DateTime.utc(2026, 11, 8, 8, 5),
      sport: RunSport.run,
      type: RunType.free,
      name: '',
      elapsedSec: 300,
      movingSec: 300,
      distanceM: 100,
      source: RunSource.gps,
      route: const [GeoPoint(0.0000001, -0.0000001, null, 0)],
    );

    expect(runGpx(tiny), contains('lat="0.0000001" lon="-0.0000001"'));
  });

  test('the shared file name has no path separator and stays short', () {
    expect(gpxFileName(run(name: '5k / 10k')), isNot(contains('/')));
    expect(gpxFileName(run(name: '')), 'miles-metal-run-1.gpx');
    expect(gpxFileName(run(name: 'x' * 80)).length, lessThanOrEqualTo(60));
  });

  test('the FIT file name sanitises exactly like the GPX one', () {
    expect(fitFileName(run(name: '5k / 10k')), isNot(contains('/')));
    expect(fitFileName(run(name: '')), 'miles-metal-run-1.fit');
    expect(fitFileName(run(name: 'A & B <fast>')), 'miles-metal-A  B fast.fit');
    expect(fitFileName(run(name: 'x' * 80)).length, lessThanOrEqualTo(60));
    expect(fitFileName(run(name: 'Morgenlauf über den Hügel')), contains('Morgenlauf'));
  });

  test('heart rate rides on each point from the latest sample at or before it', () {
    final t0 = DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch;
    final gpx = runGpx(run(hr: [
      HrSample(t0 + 299000, 141),
      HrSample(t0 - 1000, 128), // out of order: copied and sorted before use
      HrSample(t0 + 600000, 143),
    ]));

    expect(gpx, contains('xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1"'));
    expect(gpx, contains('<gpxtpx:hr>128</gpxtpx:hr>')); // first point carries the 08:00 sample
    expect(gpx.split('<trkpt')[2], contains('<gpxtpx:hr>141</gpxtpx:hr>')); // 08:05 point
    expect(gpx.split('<trkpt')[3], contains('<gpxtpx:hr>143</gpxtpx:hr>')); // 08:10 point
  });

  test('an out-of-order route point never gets a future sample', () {
    final t0 = DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch;
    final outOfOrder = RunSession(
      id: 'ooo',
      start: DateTime.utc(2026, 11, 8, 8),
      end: DateTime.utc(2026, 11, 8, 8, 1),
      sport: RunSport.run,
      type: RunType.free,
      name: '',
      elapsedSec: 60,
      movingSec: 60,
      distanceM: 300,
      source: RunSource.gps,
      route: [
        GeoPoint(51.502, -0.118, null, t0 + 20000),
        GeoPoint(51.5, -0.12, null, t0),
      ],
      hr: [HrSample(t0, 120), HrSample(t0 + 20000, 150)],
    );
    final gpx = runGpx(outOfOrder);
    final second = gpx.split('<trkpt')[2];

    expect(second, contains('<gpxtpx:hr>120</gpxtpx:hr>'));
    expect(second, isNot(contains('<gpxtpx:hr>150</gpxtpx:hr>')));
  });

  test('a stale sample past the carry window is not presented as current', () {
    final t0 = DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch;
    final gpx = runGpx(run(hr: [HrSample(t0 - 60000, 120)]));

    expect(gpx, isNot(contains('<gpxtpx:hr>')));
    expect(gpx, contains('xmlns:gpxtpx='));
  });

  test('no heart-rate namespace or extensions without samples', () {
    final gpx = runGpx(run());

    expect(gpx, isNot(contains('gpxtpx')));
  });

  test('a ride is typed as cycling and the name is escaped', () {
    final gpx = runGpx(run(name: 'A & B <fast>', sport: RunSport.ride));

    expect(gpx, contains('<type>cycling</type>'));
    expect(gpx, contains('A &amp; B &lt;fast&gt;'));
    expect(gpx, isNot(contains('A & B')));
  });
}
