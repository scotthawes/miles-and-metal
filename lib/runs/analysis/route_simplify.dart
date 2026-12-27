import 'dart:math' as math;

import '../model/run_session.dart';

List<GeoPoint> simplifyRoute(List<GeoPoint> points, {double toleranceM = 4}) {
  if (points.length <= 2) return points;

  final kx = 111320.0 * math.cos(points.first.lat * math.pi / 180);
  const ky = 111320.0;
  final xs = List<double>.filled(points.length, 0);
  final ys = List<double>.filled(points.length, 0);
  for (var i = 0; i < points.length; i++) {
    xs[i] = points[i].lon * kx;
    ys[i] = points[i].lat * ky;
  }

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

    final ax = xs[first];
    final ay = ys[first];
    final bx = xs[last];
    final by = ys[last];
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSq = dx * dx + dy * dy;

    var best = -1;
    var bestDistance = toleranceM;
    for (var i = first + 1; i < last; i++) {
      double distance;
      final piX = xs[i];
      final piY = ys[i];
      if (lengthSq == 0) {
        final px = piX - ax;
        final py = piY - ay;
        distance = math.sqrt(px * px + py * py);
      } else {
        var fraction = ((piX - ax) * dx + (piY - ay) * dy) / lengthSq;
        fraction = fraction.clamp(0.0, 1.0);
        final px = piX - (ax + fraction * dx);
        final py = piY - (ay + fraction * dy);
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
