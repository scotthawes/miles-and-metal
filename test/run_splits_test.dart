import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/splits.dart';

void main() {
  const t0 = 1762349523000;

  test('one split closes at every kilometre', () {
    final builder = SplitBuilder(startMs: t0);

    builder.add(totalM: 400, ms: t0 + 120000);
    builder.add(totalM: 1000, ms: t0 + 300000);
    builder.add(totalM: 1800, ms: t0 + 540000);
    builder.add(totalM: 2000, ms: t0 + 600000);

    expect(builder.splits, hasLength(2));
    expect(builder.splits[0].distM, 1000);
    expect(builder.splits[0].durSec, 300);
    expect(builder.splits[1].distM, 1000);
    expect(builder.splits[1].durSec, 300);
    expect(builder.partial(totalM: 2400, ms: t0 + 720000)!.distM, 400);
  });

  test('a jump across three boundaries yields three splits', () {
    final builder = SplitBuilder(startMs: t0);

    builder.add(totalM: 3000, ms: t0 + 900000);

    expect(builder.splits, hasLength(3));
    expect(builder.splits.fold<int>(0, (sum, s) => sum + s.distM), 3000);
  });

  test('splits closed by one jump share its duration instead of leaving zeros', () {
    final builder = SplitBuilder(startMs: t0);

    builder.add(totalM: 3500, ms: t0 + 30000);

    expect(builder.splits, hasLength(3));
    // Boundaries at 1000/2000/3000 m of a 3500 m jump in 30 s: proportional
    // shares of 8.57 s each, starting where the previous split ended.
    expect(builder.splits.map((s) => s.durSec), [9, 9, 9]);
    expect(builder.splits.map((s) => s.startMs), [t0, t0 + 8571, t0 + 17143]);
  });

  test('the partial split reports distance and duration since the last boundary', () {
    final builder = SplitBuilder(startMs: t0);
    builder.add(totalM: 1000, ms: t0 + 280000);

    final partial = builder.partial(totalM: 1250, ms: t0 + 340000);

    expect(partial!.distM, 250);
    expect(partial.durSec, 60);
  });

  test('no partial before the first metre', () {
    final builder = SplitBuilder(startMs: t0);

    expect(builder.partial(totalM: 0, ms: t0), isNull);
  });

  test('a mile split uses the configured length', () {
    final builder = SplitBuilder(startMs: t0, splitM: 1609.344);

    builder.add(totalM: 1610, ms: t0 + 400000);

    expect(builder.splits, hasLength(1));
    expect(builder.splits.single.distM, 1609);
  });
}
