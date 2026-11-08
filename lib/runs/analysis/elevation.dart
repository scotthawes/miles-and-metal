import '../model/run_session.dart';

const double _climbStepM = 3;

int? elevationGainM(Iterable<GeoPoint> route) {
  double? anchor;
  var climbed = 0.0;
  var samples = 0;
  for (final point in route) {
    final elevation = point.eleM;
    if (elevation == null) continue;
    samples++;
    anchor ??= elevation;
    if (elevation - anchor >= _climbStepM) {
      climbed += elevation - anchor;
      anchor = elevation;
    } else if (anchor - elevation >= _climbStepM) {
      anchor = elevation;
    }
  }
  return samples < 2 ? null : climbed.round();
}
