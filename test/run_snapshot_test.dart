import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_source.dart';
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


class FakeHr implements HrSource {
  final _controller = StreamController<HrSample>.broadcast();

  @override
  Stream<HrSample> get samples => _controller.stream;

  @override
  Stream<HrLinkState> get states => const Stream<HrLinkState>.empty();

  @override
  HrLinkState get state => HrLinkState.connected;

  @override
  HrDevice? get device => null;

  @override
  Future<bool> connect() async => true;

  @override
  Future<void> disconnect() async {}

  void emit(int ms, int bpm) => _controller.add(HrSample(ms, bpm));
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
    expect(run.elapsedSec, 40, reason: 'the 10 s between checkpoint and first fix is a restore gap');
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

  test('a restored running run does not count the dead gap', () async {
    final first = RunRecorder(location: location);
    first.start();
    for (var i = 0; i <= 3; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 10000));
      await settle();
    }
    final snapshot = jsonDecode(jsonEncode(first.snapshot())) as Map<String, dynamic>;

    final second = RunRecorder.restore(location: location, checkpoint: snapshot);
    second.start();
    const longGap = 3 * 3600 * 1000;
    location.emit(fix(51.5004, 30000 + longGap));
    await settle();
    location.emit(fix(51.5005, 30000 + longGap + 10000));
    await settle();
    final run = await second.stop();

    expect(run.elapsedSec, 40);
    expect(run.movingSec, 40);
    expect(run.distanceM, closeTo(44.48, 1));
  });

  test('a split crossing a restore gap ignores the gap in its duration', () async {
    final first = RunRecorder(location: location, splitM: 100);
    first.start();
    location.emit(fix(51.5, 0));
    await settle();
    location.emit(fix(51.5005, 10000));
    await settle();
    location.emit(fix(51.5010, 20000));
    await settle();
    expect(first.splits, hasLength(1));
    final snapshot = jsonDecode(jsonEncode(first.snapshot())) as Map<String, dynamic>;

    final second = RunRecorder.restore(location: location, splitM: 100, checkpoint: snapshot);
    second.start();
    const longGap = 3600 * 1000;
    location.emit(fix(51.5015, 20000 + longGap));
    await settle();
    location.emit(fix(51.5020, 20000 + longGap + 10000));
    await settle();
    location.emit(fix(51.5025, 20000 + longGap + 20000));
    await settle();
    final run = await second.stop();

    expect(run.elapsedSec, 40);
    expect(run.movingSec, 40);
    expect(run.splits, hasLength(2));
    expect(run.splits.last.durSec, 20);
  });

  test('a restored paused run keeps pause timing and excludes the gap', () async {
    final first = RunRecorder(location: location);
    first.start();
    location.emit(fix(51.5, 0));
    await settle();
    location.emit(fix(51.5001, 10000));
    await settle();
    first.pause();
    location.emit(fix(51.6, 30000));
    await settle();
    final snapshot = jsonDecode(jsonEncode(first.snapshot())) as Map<String, dynamic>;

    final second = RunRecorder.restore(location: location, checkpoint: snapshot);
    second.start();
    second.resume();
    const longGap = 3600 * 1000;
    location.emit(fix(51.5002, 30000 + longGap));
    await settle();
    location.emit(fix(51.5003, 30000 + longGap + 10000));
    await settle();
    final run = await second.stop();

    expect(run.elapsedSec, 40);
    expect(run.movingSec, 20);
    expect(run.route.any((p) => p.lat == 51.6), isFalse);
  });

  test('a restored run keeps heart-rate samples recorded before the checkpoint', () async {
    final hr = FakeHr();
    final first = RunRecorder(location: location, hrSource: hr);
    first.start();
    location.emit(fix(51.5, 0));
    hr.emit(t0 + 5000, 140);
    location.emit(fix(51.5001, 10000));
    hr.emit(t0 + 15000, 150);
    await settle();
    await settle();
    final snapshot = jsonDecode(jsonEncode(first.snapshot())) as Map<String, dynamic>;
    expect((snapshot['hr'] as List), hasLength(2));

    final second = RunRecorder.restore(location: location, hrSource: hr, checkpoint: snapshot);
    second.start();
    location.emit(fix(51.5002, 20000));
    hr.emit(t0 + 18000, 160);
    await settle();
    await settle();
    final run = await second.stop();

    expect(run.hr.map((s) => s.bpm), [140, 150, 160]);
  });
}
