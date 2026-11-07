import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/metrics.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

void main() {
  LoggedSession gym({int? hrAvg, int? hrMax}) => LoggedSession(
        DateTime(2026, 11, 6, 18),
        1800,
        [
          LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60), LoggedSet(8, 60)]),
        ],
        hrAvg: hrAvg,
        hrMax: hrMax,
      );

  RunSummary run({
    double meters = 5000,
    int moving = 1800,
    int? avgHr = 148,
    int? maxHr = 171,
  }) =>
      RunSummary(
        id: 'run-1',
        start: DateTime(2026, 11, 6, 7),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Run',
        distanceM: meters,
        movingSec: moving,
        avgHr: avgHr,
        maxHr: maxHr,
      );

  test('an empty range reports count and duration at zero, everything else absent', () {
    final metrics = SummaryMetrics.of(const []);

    expect(metrics[ActivityMetric.activityCount], 0);
    expect(metrics[ActivityMetric.trainedDays], 0);
    expect(metrics[ActivityMetric.duration], 0);
    expect(metrics[ActivityMetric.distance], isNull);
    expect(metrics[ActivityMetric.volume], isNull);
    expect(metrics[ActivityMetric.sets], isNull);
    expect(metrics[ActivityMetric.averageHeartRate], isNull);
    expect(metrics[ActivityMetric.maxHeartRate], isNull);
  });

  test('a cardio-only range has distance and heart rate, no volume or sets', () {
    final metrics = SummaryMetrics.of([CardioEntry(run())]);

    expect(metrics[ActivityMetric.distance], 5000);
    expect(metrics[ActivityMetric.duration], 1800);
    expect(metrics[ActivityMetric.averageHeartRate], 148);
    expect(metrics[ActivityMetric.maxHeartRate], 171);
    expect(metrics[ActivityMetric.volume], isNull);
    expect(metrics[ActivityMetric.sets], isNull);
  });

  test('a strength-only range has volume and sets, no distance', () {
    final metrics = SummaryMetrics.of([StrengthEntry(gym(hrAvg: 132, hrMax: 158))]);

    expect(metrics[ActivityMetric.volume], 960);
    expect(metrics[ActivityMetric.sets], 2);
    expect(metrics[ActivityMetric.distance], isNull);
    expect(metrics[ActivityMetric.averageHeartRate], 132);
    expect(metrics[ActivityMetric.maxHeartRate], 158);
  });

  test('a mixed range keeps distance and volume apart', () {
    final metrics = SummaryMetrics.of([
      StrengthEntry(gym()),
      CardioEntry(run()),
    ]);

    expect(metrics[ActivityMetric.activityCount], 2);
    expect(metrics[ActivityMetric.trainedDays], 1);
    expect(metrics[ActivityMetric.distance], 5000);
    expect(metrics[ActivityMetric.volume], 960);
    expect(metrics[ActivityMetric.sets], 2);
  });

  test('an all-cardio session supplies distance from set km and no sets or volume', () {
    final treadmill = LoggedSession(
      DateTime(2026, 11, 6, 18),
      1800,
      [
        LoggedExercise('treadmill', 'Treadmill', 'quads', [LoggedSet(0, 0, sec: 1800, km: 4)]),
      ],
    );

    final metrics = SummaryMetrics.of([StrengthEntry(treadmill, kind: ActivityKind.cardio)]);

    expect(metrics[ActivityMetric.distance], 4000);
    expect(metrics[ActivityMetric.sets], isNull);
    expect(metrics[ActivityMetric.volume], isNull);
    expect(metrics[ActivityMetric.activityCount], 1);
  });

  test('heart-rate averages divide by the activities that recorded it', () {
    final metrics = SummaryMetrics.of([
      StrengthEntry(gym(hrAvg: 120)),
      CardioEntry(run(avgHr: 160)),
    ]);

    expect(metrics[ActivityMetric.averageHeartRate], 140);
  });

  test('the vocabulary declares scope and unit', () {
    expect(ActivityMetric.duration.scope, MetricScope.shared);
    expect(ActivityMetric.distance.scope, MetricScope.cardioOnly);
    expect(ActivityMetric.volume.scope, MetricScope.strengthOnly);
    expect(ActivityMetric.sets.unit, MetricUnit.count);
    expect(ActivityMetric.distance.unit, MetricUnit.metres);
    expect(ActivityMetric.activityCount.aggregate, MetricAggregate.entries);
    expect(ActivityMetric.trainedDays.aggregate, MetricAggregate.distinctDays);
  });
}
