import 'interval_model.dart';

class IntervalEntered {
  const IntervalEntered(this.index, this.step);

  final int index;
  final IntervalStep step;
}

class IntervalUpdate {
  const IntervalUpdate({required this.entered, required this.countdowns, required this.finished});

  final List<IntervalEntered> entered;
  final List<int> countdowns;
  final bool finished;
}

class IntervalRecord {
  IntervalRecord(this.step);

  final IntervalStep step;
  bool reached = false;
  int actualSec = 0;
  double actualM = 0;

  factory IntervalRecord.fromJson(Map<String, dynamic> json) {
    final kind = IntervalKind.values.firstWhere(
      (value) => value.name == json['kind'],
      orElse: () => IntervalKind.work,
    );
    final record = IntervalRecord(IntervalStep(
      kind: kind,
      seconds: (json['plannedSec'] as num?)?.toInt(),
      meters: (json['plannedM'] as num?)?.toInt(),
      zone: (json['zone'] as num?)?.toInt(),
      target: json['target'] is Map
          ? StepTarget.fromJson((json['target'] as Map).cast<String, dynamic>())
          : null,
    ))
      ..reached = json['reached'] as bool? ?? true
      ..actualSec = (json['actualSec'] as num?)?.toInt() ?? 0
      ..actualM = (json['actualM'] as num?)?.toDouble() ?? 0;
    return record;
  }

  Map<String, dynamic> toJson() => {
        'kind': step.kind.name,
        if (step.seconds != null) 'plannedSec': step.seconds,
        if (step.meters != null) 'plannedM': step.meters,
        if (step.zone != null) 'zone': step.zone,
        if (step.target != null && !step.target!.isEmpty) 'target': step.target!.toJson(),
        'reached': reached,
        if (reached) 'actualSec': actualSec,
        if (reached) 'actualM': actualM.round(),
      };
}

class IntervalProgress {
  const IntervalProgress({
    required this.index,
    required this.step,
    required this.remainingSec,
    required this.remainingM,
    required this.last,
    required this.next,
  });

  final int index;
  final IntervalStep step;
  final int? remainingSec;
  final double? remainingM;
  final bool last;
  final IntervalStep? next;
}

class IntervalRunner {
  IntervalRunner(Iterable<IntervalStep> steps)
      : _steps = List.of(steps),
        _records = [for (final step in steps) IntervalRecord(step)] {
    _finished = _steps.isEmpty;
  }

  final List<IntervalStep> _steps;
  final List<IntervalRecord> _records;

  int _index = 0;
  int _lastSec = 0;
  double _lastM = 0;
  int _startSec = 0;
  double _startM = 0;
  int _countdown = -1;
  bool _started = false;
  bool _finished = false;

  List<IntervalRecord> get records => List.unmodifiable(_records);

  bool get finished => _finished;

  IntervalStep? get current => _finished || _steps.isEmpty ? null : _steps[_index];

  IntervalProgress? get progress {
    final step = current;
    if (step == null) return null;
    final elapsed = _lastSec - _startSec;
    final moved = _lastM - _startM;
    return IntervalProgress(
      index: _index,
      step: step,
      remainingSec: step.seconds == null ? null : (step.seconds! - elapsed).clamp(0, 1 << 30),
      remainingM: step.meters == null ? null : (step.meters! - moved).clamp(0, double.infinity).toDouble(),
      last: _index == _steps.length - 1,
      next: _index + 1 < _steps.length ? _steps[_index + 1] : null,
    );
  }

  IntervalUpdate update({required int movingSec, required double distanceM}) {
    final entered = <IntervalEntered>[];
    final countdowns = <int>[];
    if (_finished || _steps.isEmpty) {
      return IntervalUpdate(entered: entered, countdowns: countdowns, finished: _finished);
    }
    if (!_started) {
      _started = true;
      _startSec = movingSec;
      _startM = distanceM;
      _records[0].reached = true;
    }
    _lastSec = movingSec;
    _lastM = distanceM;

    var guard = _steps.length + 1;
    while (guard-- > 0) {
      final step = _steps[_index];
      final elapsed = movingSec - _startSec;
      final moved = distanceM - _startM;
      final done = (step.seconds != null && elapsed >= step.seconds!) ||
          (step.meters != null && moved >= step.meters!);
      if (!done) break;
      _records[_index]
        ..actualSec = elapsed.clamp(0, 1 << 30)
        ..actualM = moved;
      _index++;
      // Advance by the completed step's planned amount, not to the current
      // tick: time/distance past the boundary belongs to the next step.
      // (With sparse ticks — pauses, backgrounding — resetting to now would
      // silently discard the overshoot and restart the countdown in full.)
      _startSec += step.seconds ?? elapsed;
      _startM += step.meters ?? moved;
      _countdown = -1;
      if (_index >= _steps.length) {
        _finished = true;
        return IntervalUpdate(entered: entered, countdowns: countdowns, finished: true);
      }
      _records[_index].reached = true;
      entered.add(IntervalEntered(_index, _steps[_index]));
    }

    final step = _steps[_index];
    if (step.seconds != null) {
      final remaining = step.seconds! - (movingSec - _startSec);
      if (remaining >= 1 && remaining <= 3 && remaining != _countdown) {
        _countdown = remaining;
        countdowns.add(remaining);
      }
    }
    return IntervalUpdate(entered: entered, countdowns: countdowns, finished: false);
  }

  void seal() {
    if (_finished || !_started || _steps.isEmpty) return;
    final record = _records[_index];
    record
      ..reached = true
      ..actualSec = (_lastSec - _startSec).clamp(0, 1 << 30)
      ..actualM = _lastM - _startM;
    _finished = true;
  }

  Map<String, dynamic> snapshot({String? templateId, String? purpose, String? notes}) => {
        'templateId': ?templateId,
        if (purpose != null && purpose.isNotEmpty) 'purpose': purpose,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'steps': [for (final record in _records) record.toJson()],
      };
}
