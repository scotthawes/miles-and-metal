import 'dart:math' as math;

import 'location_source.dart';

const double _earthRadiusM = 6371000;

double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) * math.cos(_radians(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  final clamped = a.clamp(0.0, 1.0);
  return 2 * _earthRadiusM * math.atan2(math.sqrt(clamped), math.sqrt(1 - clamped));
}

double _radians(double degrees) => degrees * math.pi / 180;

class DistanceAccumulator {
  DistanceAccumulator({
    this.jitterM = 3,
    this.minSpeedMps = 0.5,
    this.maxSpeedMps = 12,
    this.maxAccuracyM = 30,
    this.minStepM = 0.5,
  });

  final double jitterM;
  final double minSpeedMps;
  final double maxSpeedMps;
  final double maxAccuracyM;
  final double minStepM;

  GeoFix? _anchor;
  double _meters = 0;

  double get meters => _meters;

  void seed(double meters) => _meters = meters;

  void reset() => _anchor = null;

  bool trusts(GeoFix fix) =>
      fix.accuracyM > 0 && fix.accuracyM <= maxAccuracyM && !(fix.lat == 0 && fix.lon == 0);

  bool add(GeoFix fix) {
    if (!trusts(fix)) return false;

    final anchor = _anchor;
    if (anchor == null) {
      _anchor = fix;
      return false;
    }

    final dt = fix.ms - anchor.ms;
    if (dt <= 0) return false;

    final moved = haversineMeters(anchor.lat, anchor.lon, fix.lat, fix.lon);
    final implied = moved / (dt / 1000);
    final speed = fix.speedMps;

    if (speed != null) {
      if (speed < minSpeedMps) {
        // Standing still: absorb the fix as the new anchor so GPS drift
        // around a fixed point never accumulates into distance.
        _anchor = fix;
        return false;
      }
      // Below the step threshold or implausibly fast: keep the anchor.
      // Re-anchoring here would discard genuine sub-step movement forever
      // (fast fix rates make every step small) and adopt jump fixes as the
      // origin for the next comparison.
      if (moved < minStepM) return false;
      if (implied > maxSpeedMps) return false;
      _anchor = fix;
      _meters += moved;
      return true;
    }

    if (moved < jitterM) return false;
    if (implied < minSpeedMps || implied > maxSpeedMps) {
      _anchor = fix;
      return false;
    }
    _anchor = fix;
    _meters += moved;
    return true;
  }
}
