import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/fit_export.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  final session = LoggedSession(DateTime(2026, 9, 27, 19, 30), 3000, [
    LoggedExercise('b', 'Barbell Bench Press', 'chest', [LoggedSet(8, 80), LoggedSet(6, 85)]),
    LoggedExercise(
        's', 'Barbell Full Squat', 'quads', [LoggedSet(5, 100, kind: SetKind.warmup), LoggedSet(5, 120)]),
  ]);

  test('el fichero FIT es válido', () {
    final bytes = workoutFit(session);
    expect(String.fromCharCodes(bytes.sublist(8, 12)), '.FIT');
    expect(fitCrc(bytes), 0, reason: 'el CRC sobre todo el fichero da 0 si es correcto');
    final dump = Platform.environment['FIT_DUMP'];
    if (dump != null) File(dump).writeAsBytesSync(bytes);
  });

  test('cada ejercicio cae en su categoría', () {
    expect(fitCategory('Barbell Bench Press'), 0);
    expect(fitCategory('Lying Leg Curl'), 15);
    expect(fitCategory('Dumbbell Biceps Curl'), 7);
    expect(fitCategory('Something new'), 65534);
  });

  test('un run FIT es válido con ruta y pulsaciones', () {
    final run = RunSession(
      id: 'r1',
      start: DateTime.utc(2026, 9, 27, 7),
      end: DateTime.utc(2026, 9, 27, 7, 30),
      sport: RunSport.run,
      type: RunType.base,
      name: 'Morning run',
      elapsedSec: 1800,
      movingSec: 1750,
      distanceM: 5000,
      source: RunSource.gps,
      avgHr: 148,
      maxHr: 171,
      route: const [
        GeoPoint(51.5, -0.12, 10, 1790400000000),
        GeoPoint(51.501, -0.12, 11, 1790400060000),
        GeoPoint(51.502, -0.12, 12, 1790400120000),
      ],
      hr: const [HrSample(1790400060000, 140), HrSample(1790400120000, 150)],
    );
    final bytes = runFit(run);
    expect(String.fromCharCodes(bytes.sublist(8, 12)), '.FIT');
    expect(fitCrc(bytes), 0);
    expect(bytes.length, greaterThan(100));
  });

  // The checks above only prove the file is well-formed. These decode the
  // record/lap/session messages back out and prove the run actually landed
  // in them: positions as semicircles, timestamps, the nearest-sample HR
  // join, altitude, and the session's average/max HR and distance.

  RunSession fixtureRun() => RunSession(
        id: 'r1',
        start: DateTime.utc(2026, 9, 27, 7),
        end: DateTime.utc(2026, 9, 27, 7, 30),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Morning run',
        elapsedSec: 1800,
        movingSec: 1750,
        distanceM: 5000,
        source: RunSource.gps,
        avgHr: 148,
        maxHr: 171,
        route: const [
          GeoPoint(51.5, -0.12, 10, 1790400000000),
          GeoPoint(51.501, -0.12, 11, 1790400060000),
          GeoPoint(51.502, -0.12, 12, 1790400120000),
        ],
        hr: const [HrSample(1790400060000, 140), HrSample(1790400120000, 150)],
      );

  test('las grabaciones FIT llevan posición, hora, altitud y pulsaciones', () {
    final messages = _decodeFit(runFit(fixtureRun()));
    final records = [
      for (final m in messages)
        if (m.global == 20) m.fields
    ];

    expect(records, hasLength(3));
    const semi = 2147483648 / 180.0;
    for (var i = 0; i < 3; i++) {
      final at = [51.5, 51.501, 51.502][i];
      expect(records[i][0], (at * semi).round(), reason: 'position_lat del punto $i');
      expect(records[i][1], (-0.12 * semi).round(), reason: 'position_long del punto $i');
      expect(records[i][2], ((10 + i + 500) * 5).round(), reason: 'altitud del punto $i');
    }
    // FIT timestamps are seconds since the FIT epoch (1989-12-31 UTC).
    expect(records.map((r) => r[253]), [
      1790400000 - 631065600,
      1790400060 - 631065600,
      1790400120 - 631065600,
    ]);
    // HR joins each point to its nearest sample: point 0 is 60 s from both
    // samples (the earlier wins the tie), then 140, then 150.
    expect(records.map((r) => r[3]), [140, 140, 150]);
    // Cumulative distance only grows along the route.
    final distances = [for (final r in records) r[5] as int];
    expect(distances.first, 0);
    expect(distances[1], greaterThan(distances.first));
    expect(distances[2], greaterThan(distances[1]));
  });

  test('un punto lejos de toda muestra no hereda pulsaciones inventadas', () {
    // One beat at the start, then a route point an hour later (strap dropped):
    // the far point must export the invalid marker, not that stale beat.
    final run = RunSession(
      id: 'r3',
      start: DateTime.utc(2026, 9, 27, 7),
      end: DateTime.utc(2026, 9, 27, 8),
      sport: RunSport.run,
      type: RunType.base,
      name: '',
      elapsedSec: 3600,
      movingSec: 3600,
      distanceM: 10000,
      source: RunSource.gps,
      route: const [
        GeoPoint(51.5, -0.12, 10, 1790400000000),
        GeoPoint(51.6, -0.12, 10, 1790403600000),
      ],
      hr: const [HrSample(1790400000000, 130)],
    );
    final records = [
      for (final m in _decodeFit(runFit(run)))
        if (m.global == 20) m.fields
    ];

    expect(records[0][3], 130);
    expect(records[1][3], 255, reason: 'sin muestra cercana, el marcador de ausencia');
  });

  test('la vuelta y la sesión FIT llevan distancia y pulsaciones medias/máximas', () {
    final messages = _decodeFit(runFit(fixtureRun()));
    final lap = messages.singleWhere((m) => m.global == 19).fields;
    final session = messages.singleWhere((m) => m.global == 18).fields;

    expect(lap[9], 5000 * 100); // total_distance, cm
    expect(lap[8], 1750 * 1000); // total_timer_time, ms of moving time
    expect(session[9], 5000 * 100);
    expect(session[16], 148); // avg_heart_rate
    expect(session[17], 171); // max_heart_rate
    expect(session[5], 1); // sport: running
  });

  test('las grabaciones y la sesión FIT llevan la cadencia', () {
    final run = RunSession(
      id: 'rcad',
      start: DateTime.utc(2026, 9, 27, 7),
      end: DateTime.utc(2026, 9, 27, 7, 30),
      sport: RunSport.run,
      type: RunType.base,
      name: 'Cadence run',
      elapsedSec: 1800,
      movingSec: 1750,
      distanceM: 5000,
      source: RunSource.gps,
      avgCadence: 178,
      maxCadence: 190,
      route: const [
        GeoPoint(51.5, -0.12, 10, 1790400000000),
        GeoPoint(51.501, -0.12, 11, 1790400060000),
        GeoPoint(51.502, -0.12, 12, 1790403720000),
      ],
      cadence: const [
        CadenceSample(1790400000000, 172),
        CadenceSample(1790400060000, 184),
      ],
    );
    final messages = _decodeFit(runFit(run));
    final records = [
      for (final m in messages)
        if (m.global == 20) m.fields
    ];
    final session = messages.singleWhere((m) => m.global == 18).fields;

    expect(records.map((r) => r[4]), [172, 184, 255]);
    expect(session[18], 178); // avg_cadence
    expect(session[19], 190); // max_cadence
  });

  test('sin pulsaciones las grabaciones llevan el marcador de ausencia (255)', () {
    final run = RunSession(
      id: 'r2',
      start: DateTime.utc(2026, 9, 27, 7),
      end: DateTime.utc(2026, 9, 27, 7, 5),
      sport: RunSport.ride,
      type: RunType.base,
      name: '',
      elapsedSec: 300,
      movingSec: 300,
      distanceM: 2000,
      source: RunSource.gps,
      route: const [GeoPoint(51.5, -0.12, null, 1790400000000)],
    );
    final messages = _decodeFit(runFit(run));
    final record = messages.singleWhere((m) => m.global == 20).fields;
    final session = messages.singleWhere((m) => m.global == 18).fields;

    expect(record[3], 255); // heart_rate invalid
    expect(record[4], 255); // cadence invalid
    expect(record[2], 65535); // altitude invalid without elevation
    expect(session[16], 255);
    expect(session[17], 255);
    expect(session[18], 255); // avg_cadence invalid
    expect(session[19], 255); // max_cadence invalid
    expect(session[5], 2); // sport: cycling
  });
}

/// One decoded FIT data message: its global message number and its field
/// values keyed by field number, read little-endian at the sizes its
/// definition declared.
class _Decoded {
  const _Decoded(this.global, this.fields);
  final int global;
  final Map<int, int> fields;
}

/// Minimal reader for the subset `_FitWriter` emits: a 14-byte header plus
/// its CRC, then definition/data records until the file CRC. Enough to
/// verify contents without pulling in a FIT SDK.
List<_Decoded> _decodeFit(Uint8List bytes) {
  final view = ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
  int u8(int at) => view.getUint8(at);
  int u16(int at) => view.getUint16(at, Endian.little);
  int i32(int at) => view.getInt32(at, Endian.little);

  expect(u8(0), 14, reason: 'header size');
  final bodyLength = view.getUint32(4, Endian.little);
  var at = 14; // the 14-byte header already includes its 2-byte CRC
  final end = at + bodyLength;
  final definitions = <int, (int, List<(int, int)>)>{}; // local -> (global, [(field, size)])
  final decoded = <_Decoded>[];

  while (at < end) {
    final header = u8(at++);
    final local = header & 0x0F;
    if (header & 0x40 != 0) {
      at++; // reserved
      at++; // architecture (0 = little-endian, the only kind written here)
      final global = u16(at);
      at += 2;
      final count = u8(at++);
      final fields = <(int, int)>[];
      for (var i = 0; i < count; i++) {
        fields.add((u8(at++), u8(at++)));
        at++; // base type
      }
      definitions[local] = (global, fields);
    } else {
      final (global, fields) = definitions[local]!;
      final values = <int, int>{};
      for (final (number, size) in fields) {
        values[number] = switch (size) {
          1 => u8(at),
          2 => u16(at),
          4 => number == 0 || number == 1 ? i32(at) : view.getUint32(at, Endian.little),
          _ => fail('unexpected field size $size'),
        };
        at += size;
      }
      decoded.add(_Decoded(global, values));
    }
  }
  expect(at, end, reason: 'the body is consumed exactly');
  return decoded;
}
