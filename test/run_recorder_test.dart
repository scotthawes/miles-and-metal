import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/adaptive_interval.dart';
import 'package:gymmane/runs/recorder/hr_source.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';

class FakeHr implements HrSource {
  final _controller = StreamController<HrSample>.broadcast();
  final _states = StreamController<HrLinkState>.broadcast();

  HrLinkState _state = HrLinkState.off;
  int connects = 0;

  @override
  Stream<HrSample> get samples => _controller.stream;

  @override
  Stream<HrLinkState> get states => _states.stream;

  @override
  HrLinkState get state => _state;

  @override
  HrDevice? get device => null;

  @override
  Future<bool> connect() async {
    connects++;
    _state = HrLinkState.connected;
    return true;
  }

  @override
  Future<void> disconnect() async {
    _state = HrLinkState.off;
  }

  void beat(int ms, int bpm) => _controller.add(HrSample(ms, bpm));
}

class FakeLocation implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast();
  final intervals = <Duration>[];

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  void setInterval(Duration interval) => intervals.add(interval);

  @override
  bool get denied => false;

  void emit(GeoFix fix) => _controller.add(fix);
}

void main() {
  const t0 = 1762349523000;
  late FakeLocation location;

  GeoFix fix(double lat, int offsetMs, {double? speed = 3.0, double accuracy = 5}) => GeoFix(
        lat: lat,
        lon: -0.12,
        ms: t0 + offsetMs,
        eleM: 10,
        accuracyM: accuracy,
        speedMps: speed,
      );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() => location = FakeLocation());

  test('a run waits for the first fix before it starts', () async {
    final recorder = RunRecorder(location: location);

    recorder.start();
    expect(recorder.state, RecorderState.waitingForFix);

    location.emit(fix(51.5, 0));
    await settle();

    expect(recorder.state, RecorderState.running);
  });

  test('fixes accumulate distance and moving time', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();

    for (var i = 0; i <= 5; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 10000));
      await settle();
    }

    expect(recorder.distanceM, closeTo(55.6, 0.5));
    expect(recorder.elapsedSec, 50);
    expect(recorder.movingSec, 50);
  });

  test('pausing holds the distance and resuming does not draw a straight line', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    expect(location.intervals, [kMovingSample], reason: 'a new run starts sampling fast');

    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));
    await settle();
    final before = recorder.distanceM;

    recorder.pause();
    location.emit(fix(51.51, 20000));
    await settle();
    recorder.resume();
    location.emit(fix(51.5101, 30000));
    location.emit(fix(51.5102, 40000));
    await settle();

    expect(before, closeTo(11.12, 0.5));
    expect(recorder.distanceM, closeTo(22.24, 0.5));
    expect(recorder.movingSec, 20);
  });

  test('stopping produces a saved run with splits', () async {
    final recorder = RunRecorder(location: location, name: 'Park loop', type: RunType.base);
    recorder.start();

    for (var i = 0; i <= 11; i++) {
      location.emit(fix(51.5 + i * 0.001, i * 10000));
      await settle();
    }

    final run = await recorder.stop();

    expect(run.name, 'Park loop');
    expect(run.type, RunType.base);
    expect(run.sport, RunSport.run);
    expect(run.source, RunSource.gps);
    expect(run.distanceM, closeTo(1223, 5));
    expect(run.splits, hasLength(1));
    expect(run.movingSec, 110);
    expect(run.end.difference(run.start).inSeconds, 110);
  });

  test('the sampling interval follows the speed', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    expect(location.intervals, [kMovingSample], reason: 'a new run starts sampling fast');

    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 1000));
    await settle();
    expect(location.intervals, [kMovingSample], reason: 'one slow fix is not stillness');
    location.emit(fix(51.5001, 2000, speed: 0));
    location.emit(fix(51.5001, 3000, speed: 0));
    await settle();
    location.emit(fix(51.5002, 4000));
    await settle();

    expect(location.intervals, [kMovingSample, kStillSample, kMovingSample]);
  });

  test('a manual lap records the distance since the previous one', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    expect(location.intervals, [kMovingSample], reason: 'a new run starts sampling fast');

    location.emit(fix(51.5, 0));
    location.emit(fix(51.5010, 10000));
    await settle();
    recorder.lap();
    location.emit(fix(51.5020, 20000));
    await settle();
    recorder.lap();

    final run = await recorder.stop();

    expect(run.laps, hasLength(2));
    expect(run.laps[0].distM, 111);
    expect(run.laps[1].distM, 111);
    expect(run.laps.every((lap) => lap.manual), isTrue);
  });

  test('a lap is ignored before the run is running', () async {
    final recorder = RunRecorder(location: location);
    recorder.lap();
    expect(recorder.laps, isEmpty);

    recorder.start();
    recorder.lap();
    expect(recorder.laps, isEmpty, reason: 'no fix yet: the run is waiting to start');
  });

  test('auto-pause triggers after five seconds below the speed threshold', () async {
    final recorder = RunRecorder(location: location, autoPause: true);
    recorder.start();

    location.emit(fix(51.5, 0, speed: 3));
    await settle();
    expect(recorder.state, RecorderState.running);

    for (var i = 1; i <= 6; i++) {
      location.emit(fix(51.5, i * 1000, speed: 0.2));
      await settle();
    }
    expect(recorder.state, RecorderState.paused);

    for (var i = 7; i <= 14; i++) {
      location.emit(fix(51.5, i * 1000, speed: 3));
      await settle();
    }

    expect(recorder.state, RecorderState.running);
    expect(recorder.movingSec, lessThan(recorder.elapsedSec));
  });

  test('auto-pause leaves a runner alone when the phone reports no speed', () async {
    final recorder = RunRecorder(location: location, autoPause: true);
    recorder.start();

    for (var i = 0; i <= 8; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 1000, speed: null));
      await settle();
    }

    expect(recorder.state, RecorderState.running,
        reason: 'sin velocidad no hay prueba de que esté quieto');
    expect(recorder.distanceM, greaterThan(50));
  });

  test('stopping while paused does not count the pause as moving time', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    expect(location.intervals, [kMovingSample], reason: 'a new run starts sampling fast');

    location.emit(fix(51.5, 0));
    await settle();
    recorder.pause();
    location.emit(fix(51.5001, 30000));
    await settle();

    final run = await recorder.stop();

    expect(run.elapsedSec, 30);
    expect(run.movingSec, 0, reason: 'la pausa sigue abierta cuando se guarda');
  });

  test('heart-rate samples land on the saved run with an average and a max', () async {
    final hr = FakeHr();
    final recorder = RunRecorder(location: location, hrSource: hr);
    recorder.start();

    location.emit(fix(51.5, 0));
    await settle();
    expect(hr.connects, 1);

    hr.beat(t0, 120);
    hr.beat(t0 + 2000, 150);
    location.emit(fix(51.5001, 2000));
    await settle();

    final run = await recorder.stop();

    expect(run.hr.map((s) => s.bpm), [120, 150]);
    expect(run.avgHr, 135);
    expect(run.maxHr, 150);
  });

  test('a run without a strap has no heart rate at all', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 2000));
    await settle();

    final run = await recorder.stop();

    expect(run.hr, isEmpty);
    expect(run.avgHr, isNull);
    expect(run.maxHr, isNull);
  });

  test('a run keeps the points it was given', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    for (var i = 0; i <= 3; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 1000));
      await settle();
    }

    final run = await recorder.stop();

    expect(run.route, hasLength(4));
    expect(run.route.first.lat, 51.5);
    expect(run.route.first.lon, -0.12);
    expect(run.route.first.eleM, 10);
    expect(run.route.first.ms, t0);
    expect(run.route.last.ms, t0 + 3000);
  });

  test('a fix the platform admits is inaccurate is not a point', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.9, 1000, accuracy: 60));
    await settle();

    final run = await recorder.stop();

    expect(run.route, hasLength(1));
  });

  test('a pause leaves a gap rather than a straight line', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 1000));
    await settle();
    recorder.pause();
    location.emit(fix(51.9, 2000));
    await settle();
    recorder.resume();
    location.emit(fix(51.9, 3000));
    await settle();

    final run = await recorder.stop();

    expect(run.route.map((p) => p.lat), [51.5, 51.5001, 51.9]);
  });

  test('a fix at or before the last point is not another point', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 1000));
    location.emit(fix(51.5002, 1000));
    location.emit(fix(51.5003, 500));
    await settle();

    final run = await recorder.stop();

    expect(run.route.map((p) => p.lat), [51.5, 51.5001]);
  });

  test('the checkpoint carries the track, through JSON', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    for (var i = 0; i <= 2; i++) {
      location.emit(fix(51.5 + i * 0.0001, i * 1000));
      await settle();
    }

    final decoded = jsonDecode(jsonEncode(recorder.snapshot())) as Map<String, dynamic>;

    expect(decoded['route'], hasLength(3));
    final restored = RunRecorder.restore(location: location, checkpoint: decoded);
    restored.start();
    location.emit(fix(51.5003, 3000));
    await settle();
    final run = await restored.stop();

    expect(run.route.map((p) => p.lat), [51.5, 51.5001, 51.5002, 51.5003]);
  });

  test('a run killed while paused comes back paused', () async {
    final recorder = RunRecorder(location: location);
    recorder.start();
    location.emit(fix(51.5, 0));
    await settle();
    recorder.pause();
    final snapshot = jsonDecode(jsonEncode(recorder.snapshot())) as Map<String, dynamic>;

    final restored = RunRecorder.restore(location: location, checkpoint: snapshot);
    restored.start();
    location.emit(fix(51.6, 1000));
    await settle();
    final run = await restored.stop();

    expect(run.route, hasLength(1), reason: 'still paused, so nothing new');
    expect(run.route.single.lat, 51.5);
  });

  test('a run auto-paused when killed auto-resumes after restore', () async {
    final recorder = RunRecorder(location: location, autoPause: true);
    recorder.start();
    location.emit(fix(51.5, 0, speed: 3));
    await settle();
    for (var i = 1; i <= 6; i++) {
      location.emit(fix(51.5, i * 1000, speed: 0.2));
      await settle();
    }
    expect(recorder.state, RecorderState.paused);
    final snapshot = jsonDecode(jsonEncode(recorder.snapshot())) as Map<String, dynamic>;

    final restored = RunRecorder.restore(location: location, checkpoint: snapshot, autoPause: true);
    restored.start();
    expect(restored.state, RecorderState.paused);

    // Moving again for the hold period must resume on its own: the pause
    // was the machine's, not the runner's.
    for (var s = 7000; s <= 13000; s += 1000) {
      location.emit(fix(51.5001, s, speed: 3));
      await settle();
    }
    expect(restored.state, RecorderState.running);
  });

  test('a manually paused run stays paused after restore even if it moves', () async {
    final recorder = RunRecorder(location: location, autoPause: true);
    recorder.start();
    location.emit(fix(51.5, 0, speed: 3));
    await settle();
    recorder.pause();
    final snapshot = jsonDecode(jsonEncode(recorder.snapshot())) as Map<String, dynamic>;

    final restored = RunRecorder.restore(location: location, checkpoint: snapshot, autoPause: true);
    restored.start();
    for (var s = 1000; s <= 7000; s += 1000) {
      location.emit(fix(51.5001, s, speed: 3));
      await settle();
    }
    expect(restored.state, RecorderState.paused);
  });

  test('the fix that ends an auto-pause is a point', () async {
    final recorder = RunRecorder(location: location, autoPause: true);
    recorder.start();
    location.emit(fix(51.5, 0));
    await settle();
    for (var i = 1; i <= 6; i++) {
      location.emit(fix(51.5, i * 1000, speed: 0.2));
      await settle();
    }
    expect(recorder.state, RecorderState.paused);

    for (var s = 7000; s <= 12000; s += 1000) {
      location.emit(fix(51.5001, s, speed: 3));
      await settle();
    }
    final run = await recorder.stop();

    expect(recorder.state, RecorderState.stopped);
    expect(run.route.last.lat, 51.5001);
  });
}
