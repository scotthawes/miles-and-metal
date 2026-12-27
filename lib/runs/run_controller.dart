import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../log/training_log.dart';
import 'model/run_session.dart';
import 'analysis/zones.dart';
import 'intervals/interval_model.dart';
import 'intervals/interval_runner.dart';
import 'recorder/hr_fallback.dart';
import 'recorder/run_recorder.dart';
import 'store/run_store.dart';

class RunController extends ChangeNotifier {
  RunController({
    required this.recorder,
    required this.store,
    this.fallback,
    this.zoneModel,
    this.template,
    this.onSave,
    this.onSaved,
    this.onForget,
    this.checkpointEvery = const Duration(seconds: 30),
  }) : _interval = template == null ? null : IntervalRunner(template.steps);

  final RunRecorder recorder;
  final RunStore store;
  final HealthHrFallback? fallback;
  final ZoneModel? zoneModel;
  final IntervalTemplate? template;
  final Future<RunSession> Function(RunSession run)? onSave;
  final void Function(RunSession run)? onSaved;
  final Future<void> Function(RunSession run)? onForget;
  final Duration checkpointEvery;

  final IntervalRunner? _interval;
  final List<IntervalEntered> _entered = [];
  final List<int> _countdowns = [];

  IntervalProgress? get intervalProgress => _interval?.progress;

  IntervalUpdate drainIntervalEvents() {
    final update = IntervalUpdate(
      entered: List.of(_entered),
      countdowns: List.of(_countdowns),
      finished: _interval?.finished ?? false,
    );
    _entered.clear();
    _countdowns.clear();
    return update;
  }

  Timer? _ticker;
  bool _disposed = false;
  RunSession? _saved;
  Completer<void>? _stopSignal;
  Future<void>? _checkpointing;

  RunSession? get saved => _saved;

  void start() {
    recorder.start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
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

  void _tick() {
    final runner = _interval;
    if (runner != null) {
      final update = runner.update(movingSec: recorder.movingSec, distanceM: recorder.distanceM);
      _entered.addAll(update.entered);
      _countdowns.addAll(update.countdowns);
    }
    notifyListeners();
  }

  Future<RunSession> stop() async {
    _ticker?.cancel();
    final stopped = await recorder.stop();
    final intervals = _interval;
    if (intervals != null) {
      intervals.update(movingSec: stopped.movingSec, distanceM: stopped.distanceM);
      intervals.seal();
      _entered.clear();
      _countdowns.clear();
    }
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
    await _checkpointing;
    var run = fallback == null ? stopped : await fallback!.apply(stopped);
    final zones = zoneModel;
    if (zones != null && run.hr.isNotEmpty) {
      run = run.withZoneSec(zones.zoneTime(run.hr));
    }
    if (intervals != null) {
      run = run.withInterval(intervals.snapshot(
        templateId: template?.id,
        purpose: template?.purpose?.wire,
        notes: template?.notes,
      ));
    }
    notifyListeners();
    return run;
  }

  Future<RunSession> save(RunSession run) async {
    final saved = onSave == null ? run : await onSave!(run);
    final ok = await TrainingLog.instance.saveRun(saved);
    if (!ok) await onForget?.call(saved);
    if (ok) onSaved?.call(saved);
    await store.clearCheckpoint();
    _saved = saved;
    notifyListeners();
    return saved;
  }

  Future<void> discard() => store.clearCheckpoint();

  Future<RunSession> finish() async {
    final run = await stop();
    return save(run);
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
