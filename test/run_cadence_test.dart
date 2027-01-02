import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/export/gpx.dart';
import 'package:gymmane/runs/import/run_import.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/cadence_tracker.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch;

  RunSession cadenceRun() => RunSession(
        id: 'cad-1',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Cadence run',
        elapsedSec: 1800,
        movingSec: 1750,
        distanceM: 5000,
        source: RunSource.gps,
        avgHr: 148,
        maxHr: 171,
        avgCadence: 178,
        maxCadence: 186,
        route: [for (var i = 0; i <= 10; i++) GeoPoint(51.5 + i * 0.0009, -0.12, 10.0 + i, t0 + i * 60000)],
        cadence: [for (var i = 0; i <= 10; i++) CadenceSample(t0 + i * 60000, 170 + i)],
      );

  group('model', () {
    test('cadence survives a JSON round trip unchanged', () {
      final run = cadenceRun();
      final restored = RunSession.fromJson(run.toJson());

      expect(restored.avgCadence, 178);
      expect(restored.maxCadence, 186);
      expect(restored.cadence.map((s) => s.spm), [for (var i = 0; i <= 10; i++) 170 + i]);
      expect(restored.toJson(), run.toJson());
    });

    test('cadence sections are absent, not null, when nothing was recorded', () {
      final minimal = RunSession(
        id: 'plain',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: '',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
      );

      final json = minimal.toJson();
      expect(json.containsKey('avgCadence'), isFalse);
      expect(json.containsKey('maxCadence'), isFalse);
      expect(json.containsKey('cadence'), isFalse);
      expect(RunSession.fromJson(json).avgCadence, isNull);
      expect(RunSession.fromJson(json).cadence, isEmpty);
    });

    test('legacy cadence values decode and malformed samples are skipped', () {
      final run = RunSession.fromJson({
        'id': 'legacy-cad',
        'start': '2026-11-08T08:00:00.000Z',
        'elapsedSec': 1800,
        'movingSec': 1800,
        'distanceM': 5000,
        'avgCadence': '178',
        'maxCadence': 186.4,
        'cadence': [
          [t0, 172],
          42,
          [t0 + 60000, '181'],
          [t0 + 120000],
        ],
      });

      expect(run.avgCadence, 178);
      expect(run.maxCadence, 186);
      expect(run.cadence.map((s) => s.spm), [172, 181]);
    });

    test('every copy keeps cadence, and the cadence setters replace it', () {
      final run = cadenceRun();

      expect(run.withHr(avgHr: 140, maxHr: 160).avgCadence, 178);
      expect(run.withHr(avgHr: 140, maxHr: 160).cadence, hasLength(11));
      expect(run.withZoneSec(const [1, 2, 3, 4, 5]).maxCadence, 186);
      expect(run.withTiming(elapsedSec: 1900, movingSec: 1800).avgCadence, 178);
      expect(run.withName('Renamed').cadence, hasLength(11));
      expect(run.withType(RunType.threshold).maxCadence, 186);
      expect(run.withAvgCadence(180).avgCadence, 180);
      expect(run.withAvgCadence(180).maxCadence, 186);
      expect(run.withAvgCadence(null).avgCadence, isNull);
      expect(run.withAvgCadence(null).toJson().containsKey('avgCadence'), isFalse);

      final replaced = run.withCadence(avgCadence: 90, maxCadence: 95, cadence: const []);
      expect(replaced.avgCadence, 90);
      expect(replaced.cadence, isEmpty);
      expect(replaced.avgHr, 148);
    });
  });

  group('tracker', () {
    test('summarise averages and maxes only plausible samples', () {
      final summary = CadenceTracker.summarise([
        CadenceSample(t0, 170),
        CadenceSample(t0 + 1, 180),
        CadenceSample(t0 + 2, 0),
        CadenceSample(t0 + 3, 999),
      ]);

      expect(summary.avg, 175);
      expect(summary.max, 180);
    });

    test('the tracker drops out-of-range and out-of-order samples', () {
      final tracker = CadenceTracker();
      tracker.add(CadenceSample(t0, 175));
      tracker.add(CadenceSample(t0, 200));
      tracker.add(CadenceSample(t0 + 1, 0));
      tracker.add(CadenceSample(t0 + 2, 301));
      tracker.add(CadenceSample(t0 + 3, 182));

      expect(tracker.samples.map((s) => s.spm), [175, 182]);
      expect(tracker.avgCadence, 179);
      expect(tracker.maxCadence, 182);
    });

    test('manual entry parses a plausible cadence and rejects the rest', () {
      expect(parseCadence('178'), 178);
      expect(parseCadence(' 90 '), 90);
      expect(parseCadence(''), isNull);
      expect(parseCadence('fast'), isNull);
      expect(parseCadence('0'), isNull);
      expect(parseCadence('301'), isNull);
    });

    test('averageCadenceIn reads a split window like the heart-rate average', () {
      final samples = [
        CadenceSample(t0, 170),
        CadenceSample(t0 + 60000, 180),
        CadenceSample(t0 + 120000, 190),
      ];

      expect(averageCadenceIn(samples, t0, 120), 175);
      expect(averageCadenceIn(samples, t0 + 120000, 60), 190);
      expect(averageCadenceIn(samples, t0 + 600000, 60), isNull);
    });
  });

  group('import', () {
    test('GPX cadence becomes samples with an average and a maximum', () {
      const gpx = '''
<?xml version="1.0"?>
<gpx version="1.1" creator="x" xmlns="http://www.topografix.com/GPX/1/1" xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">
<trk><name>Watch run</name><type>running</type><trkseg>
<trkpt lat="51.5" lon="-0.12"><time>2026-11-08T08:00:00.000Z</time><extensions><gpxtpx:TrackPointExtension><gpxtpx:cad>170</gpxtpx:cad></gpxtpx:TrackPointExtension></extensions></trkpt>
<trkpt lat="51.501" lon="-0.12"><time>2026-11-08T08:01:00.000Z</time><extensions><gpxtpx:TrackPointExtension><gpxtpx:cad>180</gpxtpx:cad></gpxtpx:TrackPointExtension></extensions></trkpt>
<trkpt lat="51.502" lon="-0.12"><time>2026-11-08T08:02:00.000Z</time><extensions><gpxtpx:TrackPointExtension><gpxtpx:cad>bad</gpxtpx:cad></gpxtpx:TrackPointExtension></extensions></trkpt>
<trkpt lat="51.503" lon="-0.12"><time>2026-11-08T08:03:00.000Z</time></trkpt>
</trkseg></trk></gpx>''';

      final run = parseImportedRuns(gpx).single;

      expect(run.cadence.map((s) => s.spm), [170, 180]);
      expect(run.avgCadence, 175);
      expect(run.maxCadence, 180);
    });

    test('TCX cadence becomes samples with an average and a maximum', () {
      const tcx = '''
<?xml version="1.0" encoding="UTF-8"?>
<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
  <Activities><Activity Sport="Biking">
    <Lap StartTime="2026-11-08T08:00:00Z">
      <TotalTimeSeconds>300.0</TotalTimeSeconds>
      <DistanceMeters>2000.0</DistanceMeters>
      <Track>
        <Trackpoint><Time>2026-11-08T08:00:00Z</Time><LatitudeDegrees>51.5</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><Cadence>85</Cadence></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:02:30Z</Time><LatitudeDegrees>51.5045</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><Cadence>90</Cadence></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:05:00Z</Time><LatitudeDegrees>51.509</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees></Trackpoint>
      </Track>
    </Lap>
  </Activity></Activities>
</TrainingCenterDatabase>''';

      final run = parseImportedRuns(tcx).single;

      expect(run.sport, RunSport.ride);
      expect(run.cadence.map((s) => s.spm), [85, 90]);
      expect(run.avgCadence, 88);
      expect(run.maxCadence, 90);
    });

    test('a file without cadence imports with cadence absent', () {
      final run = parseImportedRuns(runGpx(cadenceRun())).single;
      expect(run.avgCadence, 175);
    });
  });

  group('export', () {
    test('GPX cadence rides on each point like heart rate', () {
      final run = RunSession(
        id: 'cad-export',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: '',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        route: [
          GeoPoint(51.5, -0.12, null, t0),
          GeoPoint(51.501, -0.119, null, t0 + 300000),
          GeoPoint(51.502, -0.118, null, t0 + 600000),
        ],
        cadence: [CadenceSample(t0, 172), CadenceSample(t0 + 300000, 184), CadenceSample(t0 - 60000, 160)],
      );

      final gpx = runGpx(run);
      expect(gpx, contains('xmlns:gpxtpx='));
      expect(gpx, contains('<gpxtpx:cad>172</gpxtpx:cad>'));
      expect(gpx.split('<trkpt')[2], contains('<gpxtpx:cad>184</gpxtpx:cad>'));
      expect(gpx.split('<trkpt')[3], isNot(contains('gpxtpx:cad')));
    });

    test('a cadence export re-imports with the same samples', () {
      final run = parseImportedRuns(runGpx(cadenceRun())).single;

      expect(run.cadence.map((s) => s.spm), [for (var i = 0; i <= 10; i++) 170 + i]);
      expect(run.avgCadence, 175);
      expect(run.maxCadence, 180);
    });

    test('no cadence samples means no cadence elements', () {
      final run = cadenceRun().withCadence(avgCadence: 178, maxCadence: 186, cadence: const []);
      expect(runGpx(run), isNot(contains('gpxtpx:cad')));
    });
  });

  group('store and csv', () {
    late Directory dir;
    late RunStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('cadence_store');
      store = RunStore.forTesting(dir);
      await store.init();
    });

    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    test('the index carries the average and maximum cadence', () async {
      await store.save(cadenceRun());

      final listed = await store.list();
      expect(listed.single.avgCadence, 178);
      expect(listed.single.maxCadence, 186);
      expect(RunSummary.fromJson(listed.single.toJson()).avgCadence, 178);

      File('${dir.path}/index.json').deleteSync();
      final rebuilt = await store.list();
      expect(rebuilt.single.avgCadence, 178);
    });

    test('the runs csv gains cadence columns, empty when unrecorded', () {
      final csv = Store.instance.exportRunsCsv([
        RunSummary.of(cadenceRun()),
        RunSummary(
          id: 'plain',
          start: DateTime.utc(2026, 11, 9, 8),
          sport: RunSport.run,
          type: RunType.free,
          name: 'Plain',
          distanceM: 3000,
          movingSec: 1200,
        ),
      ]);

      final lines = csv.trim().split('\n');
      expect(lines.first, endsWith('avg_hr,max_hr,avg_cadence,max_cadence'));
      expect(lines[1], endsWith(',178,186'));
      expect(lines[2], endsWith(',,'));
    });
  });
}
