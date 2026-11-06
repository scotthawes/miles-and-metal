import 'dart:async';

import 'package:flutter/foundation.dart';

import 'model/run_session.dart';
import 'analysis/zones.dart';
import 'recorder/hr_fallback.dart';
import 'recorder/run_recorder.dart';
import 'store/run_store.dart';

class RunController extends ChangeNotifier {
  RunController({
    required this.recorder,
    required this.store,
    this.fallback,
    this.zoneModel,
    this.checkpointEvery = const Duration(seconds: 30),
  });

  final RunRecorder recorder;
  final RunStore store;
  final HealthHrFallback? fallback;
  final ZoneModel? zoneModel;
  final Duration checkpointEvery;

  Timer? _ticker;
  bool _disposed = false;
  RunSession? _saved;

  RunSession? get saved => _saved;

  void start() {
    recorder.start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    unawaited(_checkpointLoop());
  }

  void pause() {
    recorder.pause();
    notifyListeners();
  }

  void resume() {
    recorder.resume();
    notifyListeners();
  }

  void lap() {
    recorder.lap();
    notifyListeners();
  }

  void addManualDistance(double meters) {
    recorder.addManualDistance(meters);
    notifyListeners();
  }

  Future<RunSession> stop() async {
    _ticker?.cancel();
    final stopped = await recorder.stop();
    var run = fallback == null ? stopped : await fallback!.apply(stopped);
    final zones = zoneModel;
    if (zones != null && run.hr.isNotEmpty) {
      run = run.withZoneSec(zones.zoneTime(run.hr));
    }
    notifyListeners();
    return run;
  }

  Future<RunSession> save(RunSession run) async {
    await store.save(run);
    await store.clearCheckpoint();
    _saved = run;
    notifyListeners();
    return run;
  }

  Future<void> discard() => store.clearCheckpoint();

  Future<RunSession> finish() async {
    final run = await stop();
    await save(run);
    return run;
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _checkpointLoop() async {
    while (!_disposed && recorder.state != RecorderState.stopped) {
      await Future<void>.delayed(checkpointEvery);
      if (_disposed || recorder.state == RecorderState.stopped) return;
      await store.saveCheckpoint(recorder.snapshot());
    }
  }
}
