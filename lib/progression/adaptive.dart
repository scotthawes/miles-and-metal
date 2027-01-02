import 'dart:math' as math;

enum LiftMove { rep, load, hold, deload, none }

typedef WorkingSet = ({int reps, double loadKg});

const repCycle = 2;
const stallLimit = 3;

class LiftTarget {
  const LiftTarget({required this.reps, required this.loadKg});

  final int reps;
  final double loadKg;

  LiftTarget copyWith({int? reps, double? loadKg}) =>
      LiftTarget(reps: reps ?? this.reps, loadKg: loadKg ?? this.loadKg);

  @override
  bool operator ==(Object other) =>
      other is LiftTarget && other.reps == reps && (other.loadKg - loadKg).abs() < 0.0005;

  @override
  int get hashCode => Object.hash(reps, (loadKg * 1000).round());

  @override
  String toString() => '$reps×${loadKg}kg';
}

class LiftOutcome {
  const LiftOutcome(this.target, this.move, this.misses);

  final LiftTarget target;
  final LiftMove move;
  final int misses;
}

LiftOutcome advanceLift({
  required LiftTarget target,
  required int baseReps,
  required List<WorkingSet> workingSets,
  required double stepKg,
  int priorMisses = 0,
  bool assisted = false,
}) {
  if (workingSets.isEmpty) return LiftOutcome(target, LiftMove.none, priorMisses);
  final base = baseReps > 0 ? math.min(baseReps, target.reps) : target.reps;
  if (_hit(target, workingSets, assisted: assisted)) {
    if (target.reps < base + repCycle) {
      return LiftOutcome(target.copyWith(reps: target.reps + 1), LiftMove.rep, 0);
    }
    if (target.loadKg > 0 && stepKg > 0) {
      final load = assisted ? math.max(0.0, target.loadKg - stepKg) : target.loadKg + stepKg;
      return LiftOutcome(LiftTarget(reps: base, loadKg: _round3(load)), LiftMove.load, 0);
    }
    return LiftOutcome(target, LiftMove.hold, 0);
  }
  final misses = priorMisses + 1;
  if (misses >= stallLimit && target.loadKg > 0 && stepKg > 0) {
    final load = assisted ? _assistedDeload(target.loadKg, stepKg) : _deload(target.loadKg, stepKg);
    return LiftOutcome(target.copyWith(loadKg: load), LiftMove.deload, 0);
  }
  return LiftOutcome(target, LiftMove.hold, misses);
}

bool _hit(LiftTarget target, List<WorkingSet> sets, {required bool assisted}) => sets.every(
  (s) =>
      s.reps >= target.reps &&
      (assisted ? s.loadKg <= target.loadKg + 0.005 : s.loadKg >= target.loadKg - 0.005),
);

typedef JudgedLift = ({LiftTarget target, List<WorkingSet> sets});

int missedStreak(List<JudgedLift> history, {bool assisted = false}) {
  if (history.isEmpty) return 0;
  final target = history.first.target;
  var streak = 0;
  for (final session in history) {
    if (session.target != target || session.sets.isEmpty) break;
    if (_hit(target, session.sets, assisted: assisted)) break;
    streak++;
  }
  return streak;
}

double _deload(double load, double step) {
  var aim = (load * 0.9 / step).round() * step;
  if (aim >= load - 0.005) aim = load - step;
  return aim < 0.005 ? 0 : _round3(aim);
}

double _assistedDeload(double load, double step) {
  var aim = (load * 1.1 / step).round() * step;
  if (aim <= load + 0.005) aim = load + step;
  return _round3(aim);
}

double _round3(double value) => (value * 1000).round() / 1000;

class RunningBlock {
  const RunningBlock({required this.startKm, this.week = 1}) : assert(week >= 1 && week <= span);

  static const span = 4;

  final double startKm;
  final int week;

  double get targetKm => switch (week) {
    1 => _tenth(startKm),
    2 => _tenth(startKm * 1.1),
    3 => _tenth(startKm * 1.2),
    _ => _tenth(startKm * 0.7),
  };

  bool met(double km) => km + 0.0005 >= targetKm;

  RunningBlock? after(double achievedKm) {
    if (!met(achievedKm)) return null;
    if (week < span) return RunningBlock(startKm: startKm, week: week + 1);
    return RunningBlock(startKm: _tenth(startKm * 1.2));
  }

  @override
  bool operator ==(Object other) =>
      other is RunningBlock && other.week == week && (other.startKm - startKm).abs() < 0.0005;

  @override
  int get hashCode => Object.hash(week, (startKm * 1000).round());

  @override
  String toString() => 'week $week of ${_tenth(startKm)}km';
}

double _tenth(double value) => (value * 10).round() / 10;

class InjuryBackOff {
  const InjuryBackOff({required this.startDay});

  static const restoreDays = 21;

  final DateTime startDay;

  DateTime get restoredDay => startDay.add(const Duration(days: restoreDays));

  double scaleOn(DateTime day) {
    final elapsed = DateTime(day.year, day.month, day.day).difference(DateTime(startDay.year, startDay.month, startDay.day)).inDays;
    if (elapsed < 0 || elapsed >= restoreDays) return 1;
    if (elapsed < 7) return 0.5;
    if (elapsed < 14) return 0.7;
    return 0.85;
  }

  bool activeOn(DateTime day) => scaleOn(day) < 1;

  @override
  bool operator ==(Object other) => other is InjuryBackOff && other.startDay == startDay;

  @override
  int get hashCode => startDay.hashCode;
}
