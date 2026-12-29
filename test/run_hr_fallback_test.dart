import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_fallback.dart';

RunSession run({List<HrSample> hr = const [], int? avgHr, int? maxHr}) => RunSession(
  id: 'run-1',
  start: DateTime.utc(2026, 11, 5, 7),
  end: DateTime.utc(2026, 11, 5, 7, 30),
  sport: RunSport.run,
  type: RunType.base,
  name: 'Morning',
  elapsedSec: 1800,
  movingSec: 1750,
  distanceM: 5000,
  source: RunSource.gps,
  hr: hr,
  avgHr: avgHr,
  maxHr: maxHr,
);

void main() {
  const start = 1762326000000;

  test('a run with no strap takes its heart rate from Health Connect', () async {
    final fallback = HealthHrFallback(
      read: (from, to) async => [
        [start.toDouble(), 130],
        [start + 1000.0, 150],
        [start + 2000.0, 140],
      ],
    );

    final result = await fallback.apply(run());

    expect(result.avgHr, 140);
    expect(result.maxHr, 150);
    expect(result.hr.length, 3);
    expect(result.distanceM, 5000);
    expect(result.id, 'run-1');
  });

  test('a strap run keeps the strap samples and never asks Health Connect', () async {
    var asked = false;
    final fallback = HealthHrFallback(
      read: (from, to) async {
        asked = true;
        return null;
      },
    );
    final recorded = run(hr: const [HrSample(start, 121)], avgHr: 121, maxHr: 121);

    final result = await fallback.apply(recorded);

    expect(asked, isFalse);
    expect(identical(result, recorded), isTrue);
  });

  test('no Health Connect data leaves the run without heart rate', () async {
    final fallback = HealthHrFallback(read: (from, to) async => null);

    final result = await fallback.apply(run());

    expect(result.avgHr, isNull);
    expect(result.maxHr, isNull);
    expect(result.hr, isEmpty);
  });

  test('Health Connect rows that are not heart rate are ignored', () async {
    final fallback = HealthHrFallback(
      read: (from, to) async => [
        [start.toDouble()],
      ],
    );

    final result = await fallback.apply(run());

    expect(result.avgHr, isNull);
  });
}
