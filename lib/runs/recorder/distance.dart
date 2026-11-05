import 'dart:math' as math;

import 'location_source.dart';

const double _earthRadiusM = 6371000;

double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) * math.cos(_radians(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * _earthRadiusM * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

class DistanceAccumulator {
  DistanceAccumulator({this.jitterM = 3, this.gapMs = 10000});

  final double jitterM;
  final int gapMs;

  GeoFix? _anchor;
  double _meters = 0;

  double get meters => _meters;

  void reset() => _anchor = null;

  bool add(GeoFix fix) {
    final anchor = _anchor;
    if (anchor == null) {
      _anchor = fix;
      return false;
    }

    final dt = fix.ms - anchor.ms;
    if (dt <= 0) return false;

    if (dt > gapMs) {
      _anchor = fix;
      return false;
    }

    final moved = haversineMeters(anchor.lat, anchor.lon, fix.lat, fix.lon);
    _anchor = fix;
    if (moved < jitterM) return false;

    _meters += moved;
    return true;
  }
}
