import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/recorder/distance.dart';
import 'package:gymmane/runs/recorder/location_source.dart';

void main() {
  const t0 = 1762349523000;
  GeoFix at(double lat, int ms, {double lon = -0.12, double accuracy = 5, double? speed}) =>
      GeoFix(lat: lat, lon: lon, eleM: 10, ms: ms, accuracyM: accuracy, speedMps: speed);

  test('a degree of latitude is about 111.2 km', () {
    expect(haversineMeters(51.0, -0.12, 52.0, -0.12), closeTo(111195, 50));
  });

  test('consecutive fixes accumulate their true distance', () {
    final acc = DistanceAccumulator();
    var lat = 51.5;
    acc.add(at(lat, t0));
    for (var i = 1; i <= 10; i++) {
      lat += 0.0001;
      acc.add(at(lat, t0 + i * 1000));
    }

    expect(acc.meters, closeTo(111.19, 1));
  });

  test('antipodal points give a finite half-circumference, not NaN', () {
    final d = haversineMeters(0, 0, 0, 180);
    expect(d.isFinite, isTrue);
    expect(d, closeTo(20015087, 100));
    expect(haversineMeters(89.999, 0, -89.999, 180).isFinite, isTrue);
  });

  test('fast fixes with reported speed accumulate sub-step movement', () {
    // 5 Hz fixes, 0.3 m apart at 1.5 m/s: every step is under minStepM, but
    // the movement is real and must accumulate once it adds up.
    final acc = DistanceAccumulator();
    var lat = 51.5;
    acc.add(at(lat, t0, speed: 1.5));
    for (var i = 1; i <= 100; i++) {
      lat += 0.3 / 111195;
      acc.add(at(lat, t0 + i * 200, speed: 1.5));
    }

    expect(acc.meters, greaterThan(25));
  });

  test('movement under the jitter gate is ignored', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    for (var i = 1; i <= 20; i++) {
      acc.add(at(51.5 + (i.isEven ? 0.000009 : -0.000009), t0 + i * 1000));
    }

    expect(acc.meters, 0);
  });

  test('a GPS gap does not become a straight line', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(51.5001, t0 + 1000));
    final beforeGap = acc.meters;

    acc.add(at(51.51, t0 + 60000));

    expect(acc.meters, beforeGap);
  });

  test('distance resumes after a gap once fixes return', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(51.51, t0 + 60000));
    acc.add(at(51.5101, t0 + 61000));

    expect(acc.meters, closeTo(11.12, 0.5));
  });

  test('sparse fixes still count the distance between them', () {
    final acc = DistanceAccumulator();
    var lat = 51.5;
    acc.add(at(lat, t0));
    for (var i = 1; i <= 50; i++) {
      lat += 0.00135;
      acc.add(at(lat, t0 + i * 60000));
    }

    expect(acc.meters, closeTo(50 * 150, 800));
  });

  test('a long stationary drift is not distance', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(51.5002, t0 + 600000));

    expect(acc.meters, 0);
  });

  test('duplicate timestamps neither add distance nor reset the anchor', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(51.5001, t0));

    expect(acc.meters, 0);
    acc.add(at(51.5002, t0 + 10000));
    expect(acc.meters, closeTo(22.24, 0.5));
  });

  test('a slow runner is not swallowed when the platform reports speed', () {
    final acc = DistanceAccumulator();
    for (var i = 0; i <= 10; i++) {
      acc.add(at(51.5 + i * 0.0000225, t0 + i * 1000, speed: 2.5));
    }

    expect(acc.meters, closeTo(25.0, 0.6));
  });

  test('a slow runner is still counted when speed is missing', () {
    final acc = DistanceAccumulator();
    for (var i = 0; i <= 10; i++) {
      acc.add(at(51.5 + i * 0.0000225, t0 + i * 1000));
    }

    expect(acc.meters, closeTo(25.0, 1.5));
  });

  test('the platform speed lets a stationary phone ignore large wobbles', () {
    final acc = DistanceAccumulator();
    for (var i = 0; i <= 10; i++) {
      acc.add(at(51.5 + (i.isEven ? 0.00005 : -0.00005), t0 + i * 1000, speed: 0));
    }

    expect(acc.meters, 0);
  });

  test('a fix the platform admits is inaccurate is ignored', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(51.5001, t0 + 1000, accuracy: 60));

    expect(acc.meters, 0);
    acc.add(at(51.5001, t0 + 2000));
    expect(acc.meters, closeTo(11.12, 0.5));
  });

  test('a fix with no accuracy is not trusted', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0, accuracy: 0));
    acc.add(at(51.5001, t0 + 1000, accuracy: 0));

    expect(acc.meters, 0);
  });

  test('a provider with no position says 0,0 and is not trusted', () {
    final acc = DistanceAccumulator();
    acc.add(at(51.5, t0));
    acc.add(at(0, t0 + 1000, lon: 0, accuracy: 0));
    acc.add(at(0, t0 + 2000, lon: 0, accuracy: 0));

    expect(acc.meters, 0);
    acc.add(at(51.5001, t0 + 3000));
    expect(acc.meters, closeTo(11.12, 0.5));
  });
}
