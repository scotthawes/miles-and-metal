import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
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

  GeoFix fix(double lat, int offsetMs) => GeoFix(
        lat: lat,
        lon: -0.12,
        ms: t0 + offsetMs,
        eleM: 10,
        accuracyM: 5,
        speedMps: 3,
      );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() => location = FakeLocation());

  test('a snapshot carries the numbers a dead app would lose', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    for (var i = 0; i <= 3; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 10000));
      await settle();
    }
    recorder.lap();

    final snapshot = recorder.snapshot();

    expect(snapshot['start'], t0);
    expect(snapshot['distance'], closeTo(33.36, 0.5));
    expect(snapshot['laps'], hasLength(1));
  });

  test('a restored recording keeps its start, distance and laps', () async {
    final first = RunRecorder(location: location);
    first.start();
    for (var i = 0; i <= 3; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 10000));
      await settle();
    }
    first.lap();
    final snapshot = first.snapshot();

    final second = RunRecorder.restore(location: location, checkpoint: snapshot);
    second.start();
    location.emit(fix(51.5004, 40000));
    location.emit(fix(51.5005, 50000));
    await settle();
    final run = await second.stop();

    expect(run.start.millisecondsSinceEpoch, t0);
    expect(run.distanceM, closeTo(44.48, 1));
    expect(run.laps, hasLength(1));
    expect(run.elapsedSec, 50);
  });

  test('the first fix after a restore does not jump the distance', () async {
    final first = RunRecorder(location: location);
    first.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));
    await settle();

    final second = RunRecorder.restore(location: location, checkpoint: first.snapshot());
    second.start();
    location.emit(fix(51.9, 20000));
    await settle();

    expect(second.distanceM, closeTo(11.12, 0.5));
  });
}
