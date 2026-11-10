import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/analysis/zones.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_fallback.dart';
import 'package:gymmane/runs/recorder/hr_source.dart';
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

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;

  void emit(GeoFix fix) => _controller.add(fix);
}

class FakeHr implements HrSource {
  final _controller = StreamController<HrSample>.broadcast();
  HrLinkState _state = HrLinkState.off;

  @override
  Stream<HrSample> get samples => _controller.stream;

  @override
  Stream<HrLinkState> get states => const Stream.empty();

  @override
  HrLinkState get state => _state;

  @override
  HrDevice? get device => null;

  @override
  Future<bool> connect() async {
    _state = HrLinkState.connected;
    return true;
  }

  @override
  Future<void> disconnect() async {
    _state = HrLinkState.off;
  }

  void beat(int ms, int bpm) => _controller.add(HrSample(ms, bpm));
}

class _BlockingStore extends RunStore {
  _BlockingStore(super.dir) : super.forTesting();

  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> saveCheckpoint(Map<String, dynamic> checkpoint) async {
    if (!started.isCompleted) started.complete();
    await release.future;
    return super.saveCheckpoint(checkpoint);
  }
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
    TrainingLog.instance = TrainingLog(
      store: store,
      sessions: () => const [],
      isCardio: (_) => false,
    );
  });

  RunController controller({HealthHrFallback? fallback, ZoneModel? zoneModel, HrSource? hr}) =>
      RunController(
        recorder: RunRecorder(location: location, hrSource: hr),
        store: store,
        fallback: fallback,
        zoneModel: zoneModel,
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

  test('stopping hands back the run without saving it', () async {
    final run = controller();
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final stopped = await run.stop();

    expect(await store.list(), isEmpty);
    expect(stopped.distanceM, closeTo(11.12, 0.5));

    await run.save(stopped);

    expect((await store.list()).single.id, stopped.id);
    expect(await store.readCheckpoint(), isNull);
    run.dispose();
  });

  test('stopping waits for an in-flight checkpoint before returning', () async {
    final blocking = _BlockingStore(dir);
    await blocking.init();
    final run = RunController(
      recorder: RunRecorder(location: location),
      store: blocking,
      checkpointEvery: const Duration(milliseconds: 5),
    );
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));

    await blocking.started.future;
    var stopped = false;
    final stopFuture = run.stop().then((_) => stopped = true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(stopped, isFalse);

    blocking.release.complete();
    await stopFuture;

    expect(stopped, isTrue);
    run.dispose();
  });

  test('a discarded run leaves nothing behind', () async {
    final run = controller();
    run.start();
    location.emit(fix(51.5, 0));
    location.emit(fix(51.5001, 10000));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await run.stop();
    await run.discard();

    expect(await store.list(), isEmpty);
    expect(await store.readCheckpoint(), isNull);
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

  test('a saved run keeps the zone time it was measured with', () async {
    final hr = FakeHr();
    final run = controller(
      hr: hr,
      zoneModel: const ZoneModel(maxHr: 190, restingHr: 50),
    );
    run.start();
    location.emit(fix(51.5, 0));
    await Future<void>.delayed(Duration.zero);
    hr.beat(t0, 140);
    hr.beat(t0 + 10000, 140);
    location.emit(fix(51.5001, 10000));
    await Future<void>.delayed(Duration.zero);

    final saved = await run.finish();

    expect(saved.zoneSec.reduce((a, b) => a + b), 10);
    final different = const ZoneModel(maxHr: 150, restingHr: 50);
    expect(different.zoneTime(saved.hr), [0, 0, 0, 0, 10]);
    expect(saved.zoneSec, isNot(different.zoneTime(saved.hr)));
    run.dispose();
  });
}
