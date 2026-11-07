import 'activity_entry.dart';

enum MetricScope { shared, strengthOnly, cardioOnly }

enum MetricUnit { seconds, metres, kilograms, count, bpm }

enum MetricAggregate { sum, maximum, mean, entries, distinctDays }

enum ActivityMetric {
  duration(MetricScope.shared, MetricUnit.seconds, MetricAggregate.sum),
  distance(MetricScope.cardioOnly, MetricUnit.metres, MetricAggregate.sum),
  volume(MetricScope.strengthOnly, MetricUnit.kilograms, MetricAggregate.sum),
  sets(MetricScope.strengthOnly, MetricUnit.count, MetricAggregate.sum),
  averageHeartRate(MetricScope.shared, MetricUnit.bpm, MetricAggregate.mean),
  maxHeartRate(MetricScope.shared, MetricUnit.bpm, MetricAggregate.maximum),
  activityCount(MetricScope.shared, MetricUnit.count, MetricAggregate.entries),
  trainedDays(MetricScope.shared, MetricUnit.count, MetricAggregate.distinctDays);

  const ActivityMetric(this.scope, this.unit, this.aggregate);

  final MetricScope scope;
  final MetricUnit unit;
  final MetricAggregate aggregate;
}

typedef MetricReading = ({ActivityMetric metric, num value});

List<MetricReading> readingsOf(ActivityEntry entry) {
  if (entry is CardioEntry) {
    final run = entry.run;
    return [
      (metric: ActivityMetric.duration, value: run.movingSec),
      (metric: ActivityMetric.distance, value: run.distanceM),
      if (run.avgHr != null) (metric: ActivityMetric.averageHeartRate, value: run.avgHr!),
      if (run.maxHr != null) (metric: ActivityMetric.maxHeartRate, value: run.maxHr!),
    ];
  }

  final session = (entry as StrengthEntry).session;
  final readings = <MetricReading>[
    (metric: ActivityMetric.duration, value: session.durationSec),
  ];
  if (entry.kind == ActivityKind.strength) {
    readings
      ..add((metric: ActivityMetric.sets, value: session.setCount))
      ..add((metric: ActivityMetric.volume, value: session.volume));
  } else {
    final metres = session.exercises.fold<double>(
      0,
      (sum, exercise) =>
          sum + exercise.sets.fold<double>(0, (sets, set) => sets + (set.km ?? 0) * 1000),
    );
    if (metres > 0) readings.add((metric: ActivityMetric.distance, value: metres));
  }
  if (session.hrAvg != null) {
    readings.add((metric: ActivityMetric.averageHeartRate, value: session.hrAvg!));
  }
  if (session.hrMax != null) {
    readings.add((metric: ActivityMetric.maxHeartRate, value: session.hrMax!));
  }
  return readings;
}

final class SummaryMetrics {
  SummaryMetrics._(this._values);

  factory SummaryMetrics.of(Iterable<ActivityEntry> entries) {
    final totals = <ActivityMetric, num>{};
    final counts = <ActivityMetric, int>{};
    final days = <DateTime>{};
    var activities = 0;

    for (final entry in entries) {
      activities++;
      days.add(entry.day);
      for (final reading in readingsOf(entry)) {
        counts[reading.metric] = (counts[reading.metric] ?? 0) + 1;
        final aggregate = reading.metric.aggregate;
        if (aggregate == MetricAggregate.sum || aggregate == MetricAggregate.mean) {
          totals[reading.metric] = (totals[reading.metric] ?? 0) + reading.value;
        } else if (aggregate == MetricAggregate.maximum) {
          final current = totals[reading.metric];
          if (current == null || reading.value > current) {
            totals[reading.metric] = reading.value;
          }
        }
      }
    }

    final values = <ActivityMetric, num>{};
    for (final metric in ActivityMetric.values) {
      if (metric.aggregate == MetricAggregate.entries) {
        values[metric] = activities;
      } else if (metric.aggregate == MetricAggregate.distinctDays) {
        values[metric] = days.length;
      } else if (metric.aggregate == MetricAggregate.mean) {
        final count = counts[metric] ?? 0;
        if (count > 0) values[metric] = totals[metric]! / count;
      } else {
        final value = totals[metric];
        if (value != null) values[metric] = value;
      }
    }
    values[ActivityMetric.duration] ??= 0;
    values[ActivityMetric.activityCount] = activities;
    values[ActivityMetric.trainedDays] = days.length;
    return SummaryMetrics._(values);
  }

  final Map<ActivityMetric, num> _values;

  num? operator [](ActivityMetric metric) => _values[metric];

  bool has(ActivityMetric metric) => _values.containsKey(metric);
}
