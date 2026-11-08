import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../log/training_log.dart';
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
  Completer<void>? _stopSignal;
  Future<void>? _checkpointing;

  RunSession? get saved => _saved;

  void start() {
    recorder.start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    final signal = _stopSignal = Completer<void>();
    _checkpointing = _checkpointLoop(signal);
    unawaited(_checkpointing!);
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
    unawaited(HapticFeedback.selectionClick());
    notifyListeners();
  }

  void addManualDistance(double meters) {
    recorder.addManualDistance(meters);
    notifyListeners();
  }

  Future<RunSession> stop() async {
    _ticker?.cancel();
    final stopped = await recorder.stop();
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
    await _checkpointing;
    var run = fallback == null ? stopped : await fallback!.apply(stopped);
    final zones = zoneModel;
    if (zones != null && run.hr.isNotEmpty) {
      run = run.withZoneSec(zones.zoneTime(run.hr));
    }
    notifyListeners();
    return run;
  }

  Future<RunSession> save(RunSession run) async {
    await TrainingLog.instance.saveRun(run);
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

  Future<void> _checkpointLoop(Completer<void> signal) async {
    while (!_disposed && recorder.state != RecorderState.stopped) {
      await Future.any([Future<void>.delayed(checkpointEvery), signal.future]);
      if (_disposed || recorder.state == RecorderState.stopped) return;
      await store.saveCheckpoint(recorder.snapshot());
    }
  }
}
