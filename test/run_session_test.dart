import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  final saved = <String, dynamic>{
    'v': 1,
    'id': '20261105T071203Z-3f2a',
    'start': '2026-11-05T07:12:03.000Z',
    'end': '2026-11-05T08:01:44.000Z',
    'sport': 'run',
    'type': 'base',
    'name': 'Morning base',
    'elapsedSec': 2981,
    'movingSec': 2870,
    'distanceM': 8420.5,
    'avgHr': 148,
    'maxHr': 171,
    'kcal': 612,
    'source': 'gps',
    'route': [
      [51.5074, -0.1278, 12.0, 1762349523000],
      [51.5080, -0.1270, 13.5, 1762349524000],
      [51.5086, -0.1261, null, 1762349525000],
    ],
    'hr': [
      [1762349523000, 132],
      [1762349524000, 135],
    ],
    'splits': [
      {'ms': 0, 'distM': 1000, 'durSec': 286},
      {'ms': 286000, 'distM': 1000, 'durSec': 291},
    ],
    'laps': [
      {'ms': 0, 'distM': 1000, 'kind': 'auto'},
      {'ms': 577000, 'distM': 400, 'kind': 'manual'},
    ],
    'zoneSec': [312, 1400, 900, 200, 58],
    'note': 'felt easy',
  };

  test('a saved run survives a JSON round trip unchanged', () {
    final run = RunSession.fromJson(saved);

    expect(run.id, '20261105T071203Z-3f2a');
    expect(run.sport, RunSport.run);
    expect(run.type, RunType.base);
    expect(run.source, RunSource.gps);
    expect(run.start.toUtc(), DateTime.utc(2026, 11, 5, 7, 12, 3));
    expect(run.end.toUtc(), DateTime.utc(2026, 11, 5, 8, 1, 44));
    expect(run.elapsedSec, 2981);
    expect(run.movingSec, 2870);
    expect(run.distanceM, closeTo(8420.5, 0.0001));
    expect(run.avgHr, 148);
    expect(run.maxHr, 171);
    expect(run.kcal, 612);
    expect(run.note, 'felt easy');
    expect(run.zoneSec, [312, 1400, 900, 200, 58]);

    expect(run.route, hasLength(3));
    expect(run.route[0].lat, closeTo(51.5074, 1e-9));
    expect(run.route[0].lon, closeTo(-0.1278, 1e-9));
    expect(run.route[0].eleM, closeTo(12.0, 1e-9));
    expect(run.route[0].ms, 1762349523000);
    expect(run.route[2].eleM, isNull);

    expect(run.hr, hasLength(2));
    expect(run.hr[1].bpm, 135);

    expect(run.splits, hasLength(2));
    expect(run.splits[1].distM, 1000);
    expect(run.splits[1].durSec, 291);

    expect(run.laps, hasLength(2));
    expect(run.laps[1].manual, isTrue);
    expect(run.laps[0].manual, isFalse);

    expect(run.toJson(), saved);
  });

  test('optional sections are absent, not null, when there is nothing to store', () {
    final minimal = RunSession(
      id: '20261105T190000Z-0001',
      start: DateTime.utc(2026, 11, 5, 19),
      end: DateTime.utc(2026, 11, 5, 19, 30),
      sport: RunSport.ride,
      type: RunType.free,
      name: 'Evening ride',
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: 12000,
      source: RunSource.manual,
    );

    final json = minimal.toJson();

    expect(json.containsKey('route'), isFalse);
    expect(json.containsKey('hr'), isFalse);
    expect(json.containsKey('avgHr'), isFalse);
    expect(json.containsKey('note'), isFalse);
    expect(json['sport'], 'ride');
    expect(json['source'], 'manual');
    expect(json['v'], 1);
    expect(RunSession.fromJson(json).toJson(), json);
  });

  group('legacy salvage', () {
    test('numeric strings and a numeric id decode instead of throwing', () {
      final run = RunSession.fromJson({
        'id': 42,
        'start': '2026-11-05T07:12:03.000Z',
        'end': '2026-11-05T08:01:44.000Z',
        'sport': 'run',
        'type': 'base',
        'elapsedSec': '2981',
        'movingSec': 2870.7,
        'distanceM': '8420.5',
        'source': 'gps',
        'avgHr': '148',
      });

      expect(run.id, '42');
      expect(run.elapsedSec, 2981);
      expect(run.movingSec, 2870);
      expect(run.distanceM, closeTo(8420.5, 0.0001));
      expect(run.avgHr, 148);
    });

    test('malformed entries are skipped individually, good ones survive', () {
      final run = RunSession.fromJson({
        'id': 'legacy1',
        'start': '2026-11-05T07:12:03.000Z',
        'end': '2026-11-05T08:01:44.000Z',
        'elapsedSec': 2981,
        'movingSec': 2870,
        'distanceM': 8420.5,
        'route': [
          [51.5074, -0.1278, 12.0, 1762349523000],
          'junk',
          [51.509, -0.1270],
          [51.5086, -0.1261, null, 1762349525000],
        ],
        'hr': [
          [1762349523000, 132],
          42,
          [1762349524000, '135'],
        ],
        'splits': [
          {'ms': 0, 'distM': 1000, 'durSec': 286},
          {'ms': 'x'},
          'junk',
        ],
        'laps': [
          {'ms': 0, 'distM': 1000, 'kind': 'auto'},
          7,
        ],
        'zoneSec': [312, '1400', null, 900],
      });

      expect(run.route.map((p) => p.lat), [51.5074, 51.5086]);
      expect(run.hr.map((s) => s.bpm), [132, 135]);
      expect(run.splits.single.durSec, 286);
      expect(run.laps.single.manual, isFalse);
      expect(run.zoneSec, [312, 1400, 900]);
    });

    test('a missing end falls back to start, a missing start to the epoch', () {
      final noEnd = RunSession.fromJson({
        'id': 'legacy2',
        'start': '2026-11-05T07:12:03.000Z',
        'elapsedSec': 10,
        'movingSec': 10,
        'distanceM': 100,
      });
      expect(noEnd.end, noEnd.start);

      final noStart = RunSession.fromJson({
        'id': 'legacy3',
        'end': '2026-11-05T08:01:44.000Z',
        'elapsedSec': 10,
        'movingSec': 10,
        'distanceM': 100,
      });
      expect(noStart.start, DateTime.utc(1970));
      expect(noStart.end.toUtc(), DateTime.utc(2026, 11, 5, 8, 1, 44));
    });
  });

  test('an unknown sport or type falls back instead of throwing', () {
    final run = RunSession.fromJson({
      'v': 1,
      'id': 'x',
      'start': '2026-11-05T07:00:00.000Z',
      'end': '2026-11-05T07:30:00.000Z',
      'sport': 'kayak',
      'type': 'ultra',
      'elapsedSec': 1,
      'movingSec': 1,
      'distanceM': 1.0,
      'source': 'telepathy',
    });

    expect(run.sport, RunSport.run);
    expect(run.type, RunType.free);
    expect(run.source, RunSource.gps);
  });
}
