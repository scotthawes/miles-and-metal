import 'dart:math' as math;

import '../model/run_session.dart';

/// Douglas–Peucker, measured in metres on a local flat projection.
///
/// A route drawn on a phone does not need every 1 Hz fix: a straight kilometre
/// collapses to its two ends, while a corner survives. The endpoints are
/// always kept, so the shape starts and stops where the run did.
List<GeoPoint> simplifyRoute(List<GeoPoint> points, {double toleranceM = 4}) {
  if (points.length <= 2) return points;

  final kx = 111320.0 * math.cos(points.first.lat * math.pi / 180);
  const ky = 111320.0;
  double x(GeoPoint p) => p.lon * kx;
  double y(GeoPoint p) => p.lat * ky;

  final keep = List<bool>.filled(points.length, false);
  keep[0] = true;
  keep[points.length - 1] = true;

  final pending = <List<int>>[
    [0, points.length - 1],
  ];
  while (pending.isNotEmpty) {
    final range = pending.removeLast();
    final first = range[0];
    final last = range[1];
    if (last - first < 2) continue;

    final ax = x(points[first]);
    final ay = y(points[first]);
    final bx = x(points[last]);
    final by = y(points[last]);
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSq = dx * dx + dy * dy;

    var best = -1;
    var bestDistance = toleranceM;
    for (var i = first + 1; i < last; i++) {
      double distance;
      if (lengthSq == 0) {
        final px = x(points[i]) - ax;
        final py = y(points[i]) - ay;
        distance = math.sqrt(px * px + py * py);
      } else {
        var t = ((x(points[i]) - ax) * dx + (y(points[i]) - ay) * dy) / lengthSq;
        t = t.clamp(0.0, 1.0);
        final px = x(points[i]) - (ax + t * dx);
        final py = y(points[i]) - (ay + t * dy);
        distance = math.sqrt(px * px + py * py);
      }
      if (distance > bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }

    if (best >= 0) {
      keep[best] = true;
      pending.add([first, best]);
      pending.add([best, last]);
    }
  }

  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}
