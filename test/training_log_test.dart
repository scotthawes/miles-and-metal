import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

class _BrokenStore extends RunStore {
  @override
  Future<List<RunSummary>> list() async => throw StateError('broken index');
}

class _FlakyStore extends RunStore {
  _FlakyStore(this.summaries);

  final List<RunSummary> summaries;
  bool ok = true;

  @override
  Future<List<RunSummary>> list() async {
    if (!ok) throw StateError('broken index');
    return summaries;
  }
}

void main() {
  final gym = LoggedSession(
    DateTime(2026, 11, 6, 19, 0),
    3600,
    [
      LoggedExercise('bench', 'Bench', 'chest', [
        LoggedSet(8, 60),
        LoggedSet(8, 60),
      ]),
    ],
    name: 'Push',
  );

  RunSummary run(DateTime start, {double meters = 5000, int moving = 1800}) => RunSummary(
        id: 'run-${start.millisecondsSinceEpoch}',
        start: start,
        sport: RunSport.run,
        type: RunType.free,
        name: 'Run',
        distanceM: meters,
        movingSec: moving,
      );

  TrainingLog logWith({List<RunSummary> runs = const []}) => TrainingLog(
        sessions: () => [gym],
        isCardio: (id) => id == 'treadmill',
        runs: runs,
      );

  test('a run-only day is a training day', () {
    final log = logWith(runs: [run(DateTime(2026, 11, 7, 7))]);

    expect(log.trainedDaysInMonth(DateTime(2026, 11)), contains(DateTime(2026, 11, 7)));
    expect(log.activitiesOn(DateTime(2026, 11, 7)).single.kind, ActivityKind.cardio);
  });

  test('a day orders strength and cardio by when they started', () {
    final log = logWith(runs: [run(DateTime(2026, 11, 6, 7))]);

    final entries = log.activitiesOn(DateTime(2026, 11, 6));

    expect(entries.length, 2);
    expect(entries.first, isA<CardioEntry>());
    expect(entries.last, isA<StrengthEntry>());
  });

  test('a run at 23:50 belongs to the day it started', () {
    final late = run(DateTime(2026, 11, 6, 23, 50));
    final log = logWith(runs: [late]);

    final cardio = log.activitiesOn(DateTime(2026, 11, 6)).whereType<CardioEntry>();
    expect(cardio.length, 1);
    expect(log.activitiesOn(DateTime(2026, 11, 7)), isEmpty);
  });

  test('month totals count runs as workouts and time, never as sets or volume', () {
    final log = logWith(runs: [run(DateTime(2026, 11, 6, 7), meters: 3000, moving: 1080)]);

    final totals = log.monthTotals(DateTime(2026, 11));

    expect(totals.workouts, 2);
    expect(totals.seconds, gym.durationSec + 1080);
    expect(totals.sets, gym.setCount);
    expect(totals.volume, gym.volume);
  });

  test('a month without runs matches the gym store exactly', () {
    final log = logWith();

    final totals = log.monthTotals(DateTime(2026, 11));

    expect(totals.workouts, 1);
    expect(totals.seconds, gym.durationSec);
    expect(totals.sets, gym.setCount);
    expect(totals.volume, gym.volume);
  });

  test('runs outside the month are not counted', () {
    final log = logWith(runs: [run(DateTime(2026, 10, 31, 7))]);

    expect(log.monthTotals(DateTime(2026, 11)).workouts, 1);
    expect(log.activitiesInMonth(DateTime(2026, 11)).length, 1);
  });

  test('the month list is newest first', () {
    final log = logWith(runs: [
      run(DateTime(2026, 11, 2, 7)),
      run(DateTime(2026, 11, 6, 7)),
    ]);

    final starts = log.activitiesInMonth(DateTime(2026, 11)).map((e) => e.start).toList();

    expect(starts, [...starts]..sort((a, b) => b.compareTo(a)));
  });

  test('an unreadable run index degrades to gym only', () async {
    final log = TrainingLog(
      sessions: () => [gym],
      isCardio: (id) => false,
      store: _BrokenStore(),
    );

    await log.hydrate();

    expect(log.degraded, isTrue);
    expect(log.activitiesOn(DateTime(2026, 11, 6)).single, isA<StrengthEntry>());
  });

  test('a failed hydrate drops cached runs and degrades to gym only', () async {
    final store = _FlakyStore([run(DateTime(2026, 11, 6, 7))]);
    final log = TrainingLog(
      sessions: () => [gym],
      isCardio: (id) => false,
      store: store,
    );

    await log.hydrate();
    expect(log.runs, hasLength(1));

    store.ok = false;
    await log.hydrate();

    expect(log.runs, isEmpty);
    expect(log.degraded, isTrue);
    expect(log.activitiesOn(DateTime(2026, 11, 6)).single, isA<StrengthEntry>());
  });

  test('a session whose exercises are all cardio contributes no sets or volume', () {
    final treadmill = LoggedSession(
      DateTime(2026, 11, 6, 18),
      1800,
      [
        LoggedExercise('treadmill', 'Treadmill', 'quads', [LoggedSet(0, 0, sec: 1800, km: 4)]),
      ],
    );
    final log = TrainingLog(sessions: () => [treadmill], isCardio: (id) => id == 'treadmill');

    final entry = log.activitiesOn(DateTime(2026, 11, 6)).single;
    final totals = log.monthTotals(DateTime(2026, 11));

    expect(entry.kind, ActivityKind.cardio);
    expect(totals.workouts, 1);
    expect(totals.seconds, 1800);
    expect(totals.sets, 0);
    expect(totals.volume, 0);
    expect(logWith().activitiesOn(DateTime(2026, 11, 6)).single.kind, ActivityKind.strength);
  });
}
