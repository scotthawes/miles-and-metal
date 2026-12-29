import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/elevation.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  GeoPoint at(double? elevation, int ms) => GeoPoint(0, 0, elevation, ms);

  test('sums the climbs and ignores the descents', () {
    final route = [at(10, 0), at(25, 1), at(20, 2), at(32, 3)];
    expect(elevationGainM(route), 27);
  });

  test('a missing elevation is a gap, not a drop to zero', () {
    final route = [at(10, 0), at(null, 1), at(30, 2)];
    expect(elevationGainM(route), 20);
  });

  test('a descent-only route gains nothing', () {
    final route = [at(30, 0), at(20, 1), at(10, 2)];
    expect(elevationGainM(route), 0);
  });

  test('vertical GPS noise is not gain', () {
    final route = [
      at(100, 0),
      at(100.5, 1),
      at(100.2, 2),
      at(100.8, 3),
      at(103, 4),
      at(102.9, 5),
      at(103.4, 6),
    ];
    expect(elevationGainM(route), 3);
  });

  test('fewer than two samples is not a climb', () {
    expect(elevationGainM(const []), isNull);
    expect(elevationGainM([at(42, 0)]), isNull);
    expect(elevationGainM([at(null, 0), at(null, 1)]), isNull);
  });
}
