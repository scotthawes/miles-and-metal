import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/metrics.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

void main() {
  LoggedSession session(DateTime day) => LoggedSession(
        day,
        1800,
        [
          LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60), LoggedSet(8, 60)]),
        ],
      );

  RunSummary run(DateTime start) => RunSummary(
        id: 'run-${start.millisecondsSinceEpoch}',
        start: start,
        sport: RunSport.run,
        type: RunType.free,
        name: 'Run',
        distanceM: 5000,
        movingSec: 1800,
        avgHr: 148,
        maxHr: 171,
      );

  TrainingLog logWith({
    List<LoggedSession> sessions = const [],
    List<RunSummary> runs = const [],
  }) =>
      TrainingLog(
        sessions: () => sessions,
        isCardio: (id) => id == 'treadmill',
        runs: runs,
      );

  test('a range includes the first day and excludes the last', () {
    final log = logWith(
      sessions: [session(DateTime(2026, 11, 2, 18)), session(DateTime(2026, 11, 8, 18))],
      runs: [run(DateTime(2026, 11, 9, 7))],
    );

    final entries = log.activitiesInRange(DateTime(2026, 11, 2), DateTime(2026, 11, 9));

    expect(entries.map((e) => e.day).toSet(), {DateTime(2026, 11, 2), DateTime(2026, 11, 8)});
  });

  test('a week runs from the requested first weekday', () {
    final log = logWith(
      sessions: [session(DateTime(2026, 11, 1, 18)), session(DateTime(2026, 11, 2, 18))],
      runs: [run(DateTime(2026, 11, 6, 7)), run(DateTime(2026, 11, 9, 7))],
    );

    final monday = log.activitiesInWeek(DateTime(2026, 11, 6));
    final sunday = log.activitiesInWeek(DateTime(2026, 11, 6), weekStartDay: DateTime.sunday);

    expect(monday.map((e) => e.day), contains(DateTime(2026, 11, 2)));
    expect(monday.map((e) => e.day), isNot(contains(DateTime(2026, 11, 1))));
    expect(sunday.map((e) => e.day), contains(DateTime(2026, 11, 1)));
    expect(sunday.map((e) => e.day), isNot(contains(DateTime(2026, 11, 9))));
  });

  test('an activity is found by its derived id and an unknown id is null', () {
    final gym = session(DateTime(2026, 11, 6, 18));
    final log = logWith(sessions: [gym], runs: [run(DateTime(2026, 11, 6, 7))]);

    final strength = log.activitiesOn(DateTime(2026, 11, 6)).firstWhere(
          (entry) => entry.kind == ActivityKind.strength,
        );
    final cardio = log.activitiesOn(DateTime(2026, 11, 6)).firstWhere(
          (entry) => entry.kind == ActivityKind.cardio,
        );

    expect(log.activityById(strength.id)?.id, strength.id);
    expect(log.activityById(cardio.id)?.id, cardio.id);
    expect(log.activityById('cardio:0'), isNull);
    expect(log.activityById('not-an-id'), isNull);
  });

  test('activity days include days with only a run', () {
    final log = logWith(runs: [run(DateTime(2026, 11, 7, 7))]);

    expect(log.activityDays, {DateTime(2026, 11, 7)});
  });

  test('month metrics keep distance and volume in their own metrics', () {
    final log = logWith(
      sessions: [session(DateTime(2026, 11, 6, 18))],
      runs: [run(DateTime(2026, 11, 7, 7))],
    );

    final metrics = log.metricsInMonth(DateTime(2026, 11));

    expect(metrics[ActivityMetric.activityCount], 2);
    expect(metrics[ActivityMetric.trainedDays], 2);
    expect(metrics[ActivityMetric.distance], 5000);
    expect(metrics[ActivityMetric.volume], 960);
    expect(metrics[ActivityMetric.sets], 2);
  });
}
