import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/manual_location.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';

class FakeLocation implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast();

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;

  void emit(GeoFix fix) => _controller.add(fix);
}

void main() {
  const t0 = 1762349523000;
  late FakeLocation location;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  GeoFix fix(int offsetMs) =>
      GeoFix(lat: 51.5, lon: -0.12, ms: t0 + offsetMs, accuracyM: 5, speedMps: 3);

  setUp(() => location = FakeLocation());

  test('a manual source keeps ticking until it is stopped', () async {
    final source = ManualLocation(interval: const Duration(milliseconds: 10));
    final fixes = <GeoFix>[];
    source.fixes.listen(fixes.add);

    await source.start();
    await Future<void>.delayed(const Duration(milliseconds: 45));
    await source.stop();
    final afterStop = fixes.length;
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(afterStop, greaterThanOrEqualTo(2));
    expect(fixes.length, afterStop);
  });

  test('a treadmill run adds the distance the runner types', () async {
    final recorder = RunRecorder(
      location: location,
      source: RunSource.manual,
    );
    recorder.start();
    location.emit(fix(0));
    await settle();

    recorder.addManualDistance(400);
    recorder.addManualDistance(650);

    final run = await recorder.stop();

    expect(run.distanceM, 1050);
    expect(run.source, RunSource.manual);
    expect(run.route, isEmpty, reason: 'sin GPS no hay ruta que dibujar');
  });

  test('a manual split closes every kilometre the runner adds', () async {
    final recorder = RunRecorder(location: location, source: RunSource.manual);
    recorder.start();
    location.emit(fix(0));
    await settle();

    recorder.addManualDistance(1200);

    expect(recorder.splits, hasLength(1));
    expect(recorder.partialSplit?.distM, 200);
  });

  test('distance typed while paused is ignored', () async {
    final recorder = RunRecorder(location: location, source: RunSource.manual);
    recorder.start();
    location.emit(fix(0));
    await settle();
    recorder.pause();

    recorder.addManualDistance(500);

    expect(recorder.distanceM, 0);
  });
}
