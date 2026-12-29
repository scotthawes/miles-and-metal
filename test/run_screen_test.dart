import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';
import 'package:gymmane/runs/ui/run_screen.dart';
import 'package:gymmane/runs/ui/run_start_sheet.dart';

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

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  GeoFix fix(double lat, int offsetMs) =>
      GeoFix(lat: lat, lon: -0.12, ms: t0 + offsetMs, accuracyM: 5, speedMps: 3);

  test('a pace is written as minutes and seconds per kilometre', () {
    expect(paceText(null), '—');
    expect(paceText(0), '—');
    expect(paceText(-1), '—');
    expect(paceText(333), '5:33');
    expect(paceText(300), '5:00');
    expect(paceText(59.4), '0:59');
  });

  test('a pace longer than an hour is not a run pace', () {
    expect(paceText(3601), '—');
  });

  test('pacing under fifty metres is unknown rather than absurd', () async {
    final recorder = RunRecorder(location: FakeLocation());
    recorder.start();

    expect(paceOf(recorder), isNull);
  });

  test('pace comes from moving time and distance', () async {
    final location = FakeLocation();
    final recorder = RunRecorder(location: location);
    recorder.start();
    for (var i = 0; i <= 60; i++) {
      location.emit(fix(51.5 + i * 0.000075, i * 5000));
      await settle();
    }

    expect(paceOf(recorder), closeTo(600, 5));
    expect(paceText(paceOf(recorder)), '10:00');
  });

  test('ride speed is kilometres per hour with one decimal', () {
    expect(speedText(null), '—');
    expect(speedText(0), '—');
    expect(speedText(2.5), '9.0');
    expect(speedText(2.777), '10.0');
  });

  test('speed comes from the distance covered while moving', () async {
    final location = FakeLocation();
    final recorder = RunRecorder(location: location);
    recorder.start();
    for (var i = 0; i <= 60; i++) {
      location.emit(fix(51.5 + i * 0.000075, i * 5000));
      await settle();
    }

    expect(speedOf(recorder), closeTo(1.668, 0.02));
    expect(speedText(speedOf(recorder)), '6.0');
  });

  test('a run setup keeps the last choice until it is reset', () {
    RunSetup.sport = RunSport.ride;
    RunSetup.type = RunType.threshold;
    RunSetup.autoPause = true;

    expect(RunSetup.autoPause, isTrue);

    RunSetup.reset();

    expect(RunSetup.sport, RunSport.run);
    expect(RunSetup.type, RunType.free);
    expect(RunSetup.autoPause, isFalse, reason: 'la autopausa está apagada por defecto');
  });

  test('a treadmill run records manual distance and never auto-pauses', () {
    RunSetup.reset();
    RunSetup.treadmill = true;
    RunSetup.autoPause = true;

    final recorder = RunSetup.recorder(location: FakeLocation());

    expect(recorder.source, RunSource.manual, reason: 'en una cinta no hay GPS');
    expect(recorder.autoPause, isFalse, reason: 'quieto en una cinta es lo normal');
    RunSetup.reset();
  });

  test('a GPS run keeps the auto-pause the start sheet offered', () {
    RunSetup.reset();
    RunSetup.autoPause = true;

    final recorder = RunSetup.recorder(location: FakeLocation());

    expect(recorder.source, RunSource.gps);
    expect(recorder.autoPause, isTrue, reason: 'el interruptor de la hoja llega al grabador');
    RunSetup.reset();
  });

  test('a restored run keeps the sport and type it was recording', () {
    RunSetup.reset();
    RunSetup.treadmill = true;
    RunSetup.checkpoint = {'start': t0, 'sport': 'ride', 'type': 'threshold'};

    final recorder = RunSetup.recorder(location: FakeLocation());

    expect(recorder.sport, RunSport.ride);
    expect(recorder.type, RunType.threshold);
    RunSetup.reset();
  });

  test('the current speed is the one the phone reported, not the average', () async {
    final location = FakeLocation();
    final recorder = RunRecorder(location: location);
    recorder.start();

    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 1000));
    await settle();

    expect(recorder.currentSpeedMps, 3.0);
    expect(paceText(currentPaceOf(recorder)), '5:33');
  });

  test('without a reported speed the current speed comes from the last two points', () async {
    final location = FakeLocation();
    final recorder = RunRecorder(location: location);
    recorder.start();

    GeoFix bare(double lat, int offsetMs) => GeoFix(lat: lat, lon: -0.12, ms: t0 + offsetMs, accuracyM: 5);
    location.emit(bare(51.5, 0));
    location.emit(bare(51.5001, 10000));
    await settle();

    expect(recorder.currentSpeedMps, closeTo(1.1, 0.1));
  });
}
