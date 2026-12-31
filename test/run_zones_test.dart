import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/zones.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  const model = ZoneModel(maxHr: 190, restingHr: 50);

  test('five zones are cut from the heart-rate reserve', () {
    expect(model.reserve, 140);
    expect(model.bounds, [120, 134, 148, 162, 176]);
  });

  test('zone lookup uses the upper bound of each zone', () {
    expect(model.zoneFor(110), 1);
    expect(model.zoneFor(119), 1);
    expect(model.zoneFor(120), 1);
    expect(model.zoneFor(133), 1);
    expect(model.zoneFor(134), 2);
    expect(model.zoneFor(147), 2);
    expect(model.zoneFor(148), 3);
    expect(model.zoneFor(161), 3);
    expect(model.zoneFor(162), 4);
    expect(model.zoneFor(175), 4);
    expect(model.zoneFor(176), 5);
    expect(model.zoneFor(205), 5);
  });

  test('a degenerate model does not divide by zero', () {
    const flat = ZoneModel(maxHr: 150, restingHr: 150);

    expect(flat.zoneFor(100), 1);
    expect(flat.zoneFor(200), 5);
    expect(flat.bounds, hasLength(5));
  });

  test('time in zone counts the gap between samples', () {
    final samples = [
      for (var i = 0; i < 11; i++) HrSample(1762349523000 + i * 1000, 140),
    ];

    expect(model.zoneTime(samples), [0, 10, 0, 0, 0]);
  });

  test('a gap between samples is not credited to any zone', () {
    final samples = [
      HrSample(1762349523000, 140),
      HrSample(1762349524000, 140),
      HrSample(1762349584000, 140),
    ];

    expect(model.zoneTime(samples), [0, 1, 0, 0, 0]);
  });

  test('each run type has a default band', () {
    expect(bandFor(RunType.base, model)!.lowBpm, 134);
    expect(bandFor(RunType.base, model)!.highBpm, 147);

    expect(bandFor(RunType.threshold, model)!.lowBpm, 162);
    expect(bandFor(RunType.threshold, model)!.highBpm, 175);

    // The band's top edge belongs to the band's own zone, never the next.
    for (final type in [RunType.base, RunType.threshold, RunType.vo2max]) {
      final band = bandFor(type, model)!;
      expect(model.zoneFor(band.highBpm), model.zoneFor(band.lowBpm),
          reason: '$type band ${band.lowBpm}-${band.highBpm} must not overlap the next zone');
    }

    expect(bandFor(RunType.vo2max, model)!.lowBpm, 176);
    expect(bandFor(RunType.vo2max, model)!.highBpm, 190);

    expect(bandFor(RunType.free, model), isNull);
  });

  test('a per-type override replaces the default zone', () {
    final band = bandFor(RunType.base, model, overrides: const {RunType.base: 3});

    expect(band!.lowBpm, 148);
    expect(band.highBpm, 161);
  });

  test('max heart rate defaults from age and stays in a sane range', () {
    expect(defaultMaxHr(30), 190);
    expect(defaultMaxHr(10), 210);
    expect(defaultMaxHr(120), 120);
  });
  RunSession run({List<int> zoneSec = const [], List<HrSample> hr = const []}) => RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 6, 7),
        end: DateTime.utc(2026, 11, 6, 7, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: '',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        zoneSec: zoneSec,
        hr: hr,
      );

  test('the zone time recorded with the run wins', () {
    final recorded = run(zoneSec: const [10, 20, 30, 40, 50]);
    expect(zoneTimeOf(recorded, model), const [10, 20, 30, 40, 50]);
  });

  test('samples fill in when no zone time was stored', () {
    final sampled = run(hr: [for (var i = 0; i < 6; i++) HrSample(i * 5000, 130 + i * 8)]);
    final zones = zoneTimeOf(sampled, model);

    expect(zones.fold<int>(0, (sum, value) => sum + value), 25);
  });

  test('a split averages only the samples inside it', () {
    final samples = [for (var i = 0; i < 6; i++) HrSample(i * 5000, 100 + i * 10)];

    expect(averageHrIn(samples, 0, 10), 105);
    expect(averageHrIn(samples, 10000, 10), 125);
    expect(averageHrIn(samples, 60000, 10), isNull);
  });

}
