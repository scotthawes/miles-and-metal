import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/export/gpx.dart';
import 'package:gymmane/runs/import/run_import.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final t0 = DateTime.utc(2026, 11, 8, 8).millisecondsSinceEpoch;

  RunSession fixture() => RunSession(
        id: 'orig-1',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Morning loop',
        elapsedSec: 1800,
        movingSec: 1750,
        distanceM: 5200,
        source: RunSource.gps,
        avgHr: 148,
        maxHr: 171,
        route: [
          for (var i = 0; i <= 10; i++)
            GeoPoint(51.5 + i * 0.0009, -0.12, 10.0 + i, t0 + i * 180000),
        ],
        hr: [
          for (var i = 0; i <= 10; i++) HrSample(t0 + i * 180000, 140 + i * 3),
        ],
      );

  group('GPX round trip', () {
    test('a Soleus GPX export re-imports to an equivalent run', () {
      final runs = parseImportedRuns(runGpx(fixture()));

      expect(runs, hasLength(1));
      final run = runs.single;
      expect(run.source, RunSource.imported);
      expect(run.sport, RunSport.run);
      expect(run.name, 'Morning loop');
      expect(run.route, hasLength(11));
      expect(run.route.first.lat, closeTo(51.5, 1e-6));
      expect(run.route.last.lat, closeTo(51.5 + 10 * 0.0009, 1e-6));
      expect(run.route.first.eleM, closeTo(10, 0.01));
      expect(run.hr.map((s) => s.bpm), [for (var i = 0; i <= 10; i++) 140 + i * 3]);
      expect(run.distanceM, greaterThan(1000));
      expect(run.splits, isNotEmpty);
      expect(run.splits.fold<int>(0, (a, s) => a + s.durSec), lessThanOrEqualTo(run.movingSec));
      expect(run.avgHr, run.hr.map((s) => s.bpm).reduce((a, b) => a + b) ~/ run.hr.length);
    });

    test('detection recognises GPX and TCX documents', () {
      expect(looksLikeRunXml(runGpx(fixture())), isTrue);
      expect(looksLikeRunXml(_tcx), isTrue);
      expect(looksLikeRunXml('{"sessions": []}'), isFalse);
      expect(looksLikeRunXml('Date,Exercise,Reps\n2024-01-01,Bench,5'), isFalse);
    });
  });

  group('TCX', () {
    test('laps become the splits and carry times/distances', () {
      final runs = parseImportedRuns(_tcx);

      expect(runs, hasLength(1));
      final run = runs.single;
      expect(run.sport, RunSport.run);
      expect(run.route, hasLength(6));
      expect(run.hr.map((s) => s.bpm), [130, 145, 150, 160, 165, 155]);
      expect(run.splits.map((s) => s.distM), [1000, 1000]);
      expect(run.splits.map((s) => s.durSec), [300, 290]);
      expect(run.movingSec, 590);
      expect(run.laps, hasLength(1));
      expect(run.laps.single.manual, isFalse);
    });
  });

  group('tolerance', () {
    test('malformed points are skipped, good ones survive', () {
      final messy = '''
<?xml version="1.0"?>
<gpx version="1.1" creator="x" xmlns="http://www.topografix.com/GPX/1/1">
<trk><name>Messy</name><trkseg>
<trkpt lat="51.5" lon="-0.12"><time>2026-11-08T08:00:00.000Z</time></trkpt>
<trkpt lon="-0.12"><time>2026-11-08T08:01:00.000Z</time></trkpt>
<trkpt lat="oops" lon="-0.12"><time>2026-11-08T08:02:00.000Z</time></trkpt>
<trkpt lat="51.501" lon="-0.12"><time>not-a-time</time></trkpt>
<trkpt lat="51.502" lon="-0.12"><ele>bad</ele><time>2026-11-08T08:03:00.000Z</time><extensions><gpxtpx:TrackPointExtension><gpxtpx:hr>notanumber</gpxtpx:hr></gpxtpx:TrackPointExtension></extensions></trkpt>
<trkpt lat="51.503" lon="-0.12"><time>2026-11-08T08:04:00.000Z</time></trkpt>
</trkseg></trk></gpx>''';
      final runs = parseImportedRuns(messy);

      expect(runs, hasLength(1));
      expect(runs.single.route.map((p) => p.lat), [51.5, 51.502, 51.503]);
      expect(runs.single.hr, isEmpty, reason: 'the bad HR value is dropped, not parsed');
      expect(runs.single.name, 'Messy');
    });

    test('a truncated document keeps the complete prefix', () {
      final gpx = runGpx(fixture());
      var fourth = 0;
      for (var i = 0; i < 4; i++) {
        fourth = gpx.indexOf('<trkpt', fourth + 1);
      }
      final cut = gpx.substring(0, fourth + 40);
      final runs = parseImportedRuns('$cut\n</trkseg></trk></gpx>');

      expect(runs.single.route.length, lessThan(fixture().route.length));
      expect(runs.single.route, isNotEmpty);
    });

    test('garbage in, nothing out, no throw', () {
      expect(parseImportedRuns(''), isEmpty);
      expect(parseImportedRuns('<gpx><trkpt lat="x"'), isEmpty);
      expect(parseImportedRuns('plain text'), isEmpty);
    });
  });

  group('Health Connect guard', () {
    const channel = MethodChannel('gymmane/health');
    final calls = <MethodCall>[];

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      fit.resetAllData();
      fit.hcWrite = true;
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          calls.add(call);
          return true;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });

    test('an imported run is never written back to Health Connect', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final run = parseImportedRuns(runGpx(fixture())).single;

      final saved = await fit.healthSaveRun(run, update: true);

      expect(saved.hcRecordId, isNull);
      expect(calls.where((c) => c.method == 'writeRun'), isEmpty);
    });
  });
}

const _tcx = '''
<?xml version="1.0" encoding="UTF-8"?>
<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
  <Activities><Activity Sport="Running">
    <Id>2026-11-08T08:00:00Z</Id>
    <Lap StartTime="2026-11-08T08:00:00Z">
      <TotalTimeSeconds>300.0</TotalTimeSeconds>
      <DistanceMeters>1000.0</DistanceMeters>
      <Track>
        <Trackpoint><Time>2026-11-08T08:00:00Z</Time><LatitudeDegrees>51.5</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><HeartRateBpm><Value>130</Value></HeartRateBpm></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:02:30Z</Time><LatitudeDegrees>51.5045</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><HeartRateBpm><Value>145</Value></HeartRateBpm></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:05:00Z</Time><LatitudeDegrees>51.509</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><HeartRateBpm><Value>150</Value></HeartRateBpm></Trackpoint>
      </Track>
    </Lap>
    <Lap StartTime="2026-11-08T08:05:00Z">
      <TotalTimeSeconds>290.0</TotalTimeSeconds>
      <DistanceMeters>1000.0</DistanceMeters>
      <Track>
        <Trackpoint><Time>2026-11-08T08:05:00Z</Time><LatitudeDegrees>51.509</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><HeartRateBpm><Value>160</Value></HeartRateBpm></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:07:30Z</Time><LatitudeDegrees>51.5135</LatitudeDegrees><LongitudeDegrees>-0.12</LongitudeDegrees><HeartRateBpm><Value>165</Value></HeartRateBpm></Trackpoint>
        <Trackpoint><Time>2026-11-08T08:09:50Z</Time><LatitudeDegrees>51.518</LatitudeDegrees><LongitudeDegrees>-0.1245</LongitudeDegrees><HeartRateBpm><Value>155</Value></HeartRateBpm></Trackpoint>
      </Track>
    </Lap>
  </Activity></Activities>
</TrainingCenterDatabase>''';
