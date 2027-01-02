import 'dart:math' as math;

import 'activity_entry.dart';
import 'metrics.dart';

class TrainingLoadDay {
  const TrainingLoadDay({
    required this.day,
    required this.load,
    required this.ctl,
    required this.atl,
    required this.tsb,
  });

  final DateTime day;
  final double load;
  final double ctl;
  final double atl;
  final double tsb;

  @override
  bool operator ==(Object other) =>
      other is TrainingLoadDay &&
      other.day == day &&
      (other.load - load).abs() < 0.0005 &&
      (other.ctl - ctl).abs() < 0.0005 &&
      (other.atl - atl).abs() < 0.0005 &&
      (other.tsb - tsb).abs() < 0.0005;

  @override
  int get hashCode => Object.hash(
    day,
    (load * 1000).round(),
    (ctl * 1000).round(),
    (atl * 1000).round(),
    (tsb * 1000).round(),
  );
}

class TrainingLoad {
  const TrainingLoad._(this.days);

  static const chronicTau = 42.0;
  static const acuteTau = 7.0;
  static const hrLessIntensity = 0.7;
  static const spikeRatio = 1.3;
  static const spikeMinDays = 28;

  final List<TrainingLoadDay> days;

  TrainingLoadDay? get latest => days.isEmpty ? null : days.last;

  bool get present => latest != null && days.any((day) => day.load > 0);

  double get weeklyLoad {
    var total = 0.0;
    for (final day in days.skip(days.length > 7 ? days.length - 7 : 0)) {
      total += day.load;
    }
    return total;
  }

  double? get acuteChronic {
    final last = latest;
    if (last == null || last.ctl <= 0) return null;
    return last.atl / last.ctl;
  }

  bool get spiked {
    final ratio = acuteChronic;
    return ratio != null && days.length >= spikeMinDays && ratio > spikeRatio;
  }

  bool get stale {
    final last = latest;
    return last != null && last.ctl > 0 && days.length >= 7 && weeklyLoad == 0;
  }
}

double activityLoad(ActivityEntry entry, {required int maxHr, required int restingHr}) {
  final minutes = entry.durationSec / 60;
  if (minutes <= 0) return 0;
  int? avgHr;
  for (final reading in readingsOf(entry)) {
    if (reading.metric == ActivityMetric.averageHeartRate) avgHr = reading.value.toInt();
  }
  final reserve = maxHr - restingHr;
  if (avgHr == null || reserve <= 0) return minutes * TrainingLoad.hrLessIntensity;
  final fraction = ((avgHr - restingHr) / reserve).clamp(0.0, 1.0).toDouble();
  return minutes * fraction;
}

TrainingLoad trainingLoadOf(
  Iterable<ActivityEntry> entries, {
  required DateTime through,
  required int maxHr,
  required int restingHr,
}) {
  final throughDay = DateTime(through.year, through.month, through.day);
  final byDay = <DateTime, double>{};
  DateTime? first;
  for (final entry in entries) {
    final day = entry.day;
    if (day.isAfter(throughDay)) continue;
    byDay[day] = (byDay[day] ?? 0) + activityLoad(entry, maxHr: maxHr, restingHr: restingHr);
    if (first == null || day.isBefore(first)) first = day;
  }
  if (first == null) return const TrainingLoad._([]);
  final kCtl = 1 - math.exp(-1 / TrainingLoad.chronicTau);
  final kAtl = 1 - math.exp(-1 / TrainingLoad.acuteTau);
  final days = <TrainingLoadDay>[];
  var ctl = 0.0;
  var atl = 0.0;
  var day = first;
  while (!day.isAfter(throughDay)) {
    final load = byDay[day] ?? 0;
    final tsb = ctl - atl;
    if (days.isEmpty) {
      ctl = load;
      atl = load;
    } else {
      ctl += (load - ctl) * kCtl;
      atl += (load - atl) * kAtl;
    }
    days.add(TrainingLoadDay(day: day, load: load, ctl: ctl, atl: atl, tsb: tsb));
    day = day.add(const Duration(days: 1));
  }
  return TrainingLoad._(List.unmodifiable(days));
}
