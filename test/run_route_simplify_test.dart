import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/route_simplify.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  GeoPoint at(double lat, double lon, int ms) => GeoPoint(lat, lon, null, ms);

  test('a straight line collapses to its two ends', () {
    final points = [for (var i = 0; i < 60; i++) at(51.5 + i * 0.0001, -0.12, i * 1000)];

    final simplified = simplifyRoute(points);

    expect(simplified.length, 2);
    expect(simplified.first.ms, points.first.ms);
    expect(simplified.last.ms, points.last.ms);
  });

  test('a corner survives simplification', () {
    final points = [
      for (var i = 0; i <= 20; i++) at(51.5, -0.12 + i * 0.0001, i * 1000),
      for (var i = 1; i <= 20; i++) at(51.5 + i * 0.0001, -0.118, (20 + i) * 1000),
    ];

    final simplified = simplifyRoute(points);

    expect(simplified.length, 3);
    expect(simplified[1].ms, 20000);
  });

  test('a wobble under the tolerance is dropped, a bigger one is kept', () {
    final small = [at(51.5, -0.12, 0), at(51.5, -0.1199999, 1000), at(51.5, -0.118, 2000)];
    final large = [at(51.5, -0.12, 0), at(51.5002, -0.119, 1000), at(51.5, -0.118, 2000)];

    expect(simplifyRoute(small).length, 2);
    expect(simplifyRoute(large).length, 3);
  });

  test('routes too short to simplify are returned as they are', () {
    expect(simplifyRoute(const []), isEmpty);
    final single = [at(51.5, -0.12, 0)];
    final pair = [at(51.5, -0.12, 0), at(51.5001, -0.12, 1000)];

    expect(simplifyRoute(single), same(single));
    expect(simplifyRoute(pair), same(pair));
  });

  test('every kept point is one of the original fixes, in order', () {
    final points = [
      for (var i = 0; i < 100; i++)
        at(51.5 + 0.0001 * (i % 7) + 0.00001 * i, -0.12 + 0.00001 * i, i * 1000),
    ];

    final simplified = simplifyRoute(points, toleranceM: 2);

    var lastMs = -1;
    for (final point in simplified) {
      expect(points.contains(point), isTrue);
      expect(point.ms, greaterThan(lastMs));
      lastMs = point.ms;
    }
  });

  test('a 10 km 1 Hz curvy route simplifies within the render budget', () {
    const kx = 111320.0;
    final ky = 111320.0;
    final points = [
      for (var i = 0; i <= 3600; i++)
        at(
          51.5 + (15 * math.sin(i * 2.78 / 25)) / ky,
          -0.12 + (i * 2.78) / (kx * math.cos(51.5 * math.pi / 180)),
          i * 1000,
        ),
    ];
    // Warm the JIT before timing so a cold first call does not dominate.
    final warm = simplifyRoute(points);
    expect(warm.length, greaterThan(2));
    final samples = <int>[];
    for (var run = 0; run < 3; run++) {
      final watch = Stopwatch()..start();
      final simplified = simplifyRoute(points);
      watch.stop();
      expect(simplified.length, warm.length);
      samples.add(watch.elapsedMicroseconds);
    }
    samples.sort();
    expect(samples.first, lessThan(const Duration(milliseconds: 100).inMicroseconds));
  });
}
