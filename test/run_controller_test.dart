import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/recorder/hr_fallback.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';
import 'package:gymmane/runs/run_controller.dart';
import 'package:gymmane/runs/store/run_store.dart';

class FakeLocation implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast();

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  void emit(GeoFix fix) => _controller.add(fix);
}

void main() {
  const t0 = 1762349523000;
  late FakeLocation location;
  late Directory dir;
  late RunStore store;

  GeoFix fix(double lat, int offsetMs) => GeoFix(
        lat: lat,
        lon: -0.12,
        ms: t0 + offsetMs,
        eleM: 10,
        accuracyM: 5,
        speedMps: 3,
      );

  setUp(() async {
    location = FakeLocation();
    dir = await Directory.systemTemp.createTemp('run_controller');
    store = RunStore.forTesting(dir);
    await store.init();
  });

  RunController controller({HealthHrFallback? fallback}) => RunController(
        recorder: RunRecorder(location: location),
        store: store,
        fallback: fallback,
        checkpointEvery: const Duration(milliseconds: 5),
      );

  test('a checkpoint is written while the run is live', () async {
    final run = controller();
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));

    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(await store.readCheckpoint(), isNotNull);
    await run.finish();
    run.dispose();
  });

  test('finishing saves the run and clears the checkpoint', () async {
    final run = controller();
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final saved = await run.finish();

    expect(await store.readCheckpoint(), isNull);
    expect((await store.list()).single.id, saved.id);
    expect(saved.distanceM, closeTo(11.12, 0.5));
    run.dispose();
  });

  test('a run with no strap takes its heart rate from the fallback', () async {
    final run = controller(
      fallback: HealthHrFallback(
        read: (from, to) async => [
          [from.millisecondsSinceEpoch.toDouble(), 141],
          [from.millisecondsSinceEpoch + 1000.0, 149],
        ],
      ),
    );
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));

    final saved = await run.finish();

    expect(saved.avgHr, 145);
    expect(saved.maxHr, 149);
    run.dispose();
  });
}
