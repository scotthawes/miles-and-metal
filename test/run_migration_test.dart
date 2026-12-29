import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/migration/outdoor_cardio.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  DateTime day = DateTime(2026, 11, 5, 8, 30);

  LoggedSet km(double value) => LoggedSet(0, 0, km: value, sec: 300);

  LoggedSession session(List<LoggedExercise> exercises, {int minutes = 45, int? hrAvg, int? hrMax}) =>
      LoggedSession(
        day,
        minutes * 60,
        exercises,
        name: 'Morning',
        hrAvg: hrAvg,
        hrMax: hrMax,
      );

  test('an outdoor run becomes a run and leaves the gym session', () {
    final run = LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [km(5), km(3.42)]);
    final bench = LoggedExercise('bench-press', 'Bench Press', 'chest', [LoggedSet(5, 100)]);

    final result = migrateOutdoorCardio([
      session([run, bench], hrAvg: 148, hrMax: 171),
    ]);

    expect(result.runs, hasLength(1));
    final migrated = result.runs.single;
    expect(migrated.sport, RunSport.run);
    expect(migrated.source, RunSource.manual);
    expect(migrated.distanceM, closeTo(8420, 0.001));
    expect(migrated.movingSec, 600, reason: 'dos series de 300 s');
    expect(migrated.elapsedSec, 600);
    expect(migrated.avgHr, 148);
    expect(migrated.maxHr, 171);
    expect(migrated.start, day.subtract(const Duration(minutes: 10)));
    expect(migrated.end, day);
    expect(migrated.migratedFrom, isNotNull);

    expect(result.sessions, hasLength(1));
    expect(result.sessions.single.exercises.map((e) => e.id), ['bench-press']);
  });

  test('a cardio set with no seconds falls back to the session length', () {
    final run = LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [LoggedSet(0, 0, km: 5)]);

    final result = migrateOutdoorCardio([session([run], minutes: 30)]);

    expect(result.runs.single.movingSec, 30 * 60);
  });

  test('a session that only held cardio is removed entirely', () {
    final run = LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [km(10)]);

    final result = migrateOutdoorCardio([session([run])]);

    expect(result.runs, hasLength(1));
    expect(result.sessions, isEmpty);
  });

  test('an outdoor ride becomes a ride, and other cardio stays put', () {
    final ride = LoggedExercise('outdoor-cycling', 'Outdoor Cycling', 'quads', [km(30)]);
    final swim = LoggedExercise('swim', 'Swimming', 'back', [LoggedSet(0, 0, sec: 1800)]);

    final result = migrateOutdoorCardio([session([ride, swim])]);

    expect(result.runs.single.sport, RunSport.ride);
    expect(result.sessions.single.exercises.map((e) => e.id), ['swim']);
  });

  test('a gym-only session is untouched and produces no runs', () {
    final bench = LoggedExercise('bench-press', 'Bench Press', 'chest', [LoggedSet(5, 100)]);

    final result = migrateOutdoorCardio([session([bench])]);

    expect(result.runs, isEmpty);
    expect(result.sessions.single.exercises.map((e) => e.id), ['bench-press']);
  });

  test('migrating twice adds nothing the second time', () {
    final run = LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [km(5)]);

    final once = migrateOutdoorCardio([session([run])]);
    final twice = migrateOutdoorCardio(once.sessions);

    expect(once.runs, hasLength(1));
    expect(twice.runs, isEmpty);
    expect(twice.sessions, isEmpty);
  });

  test('a run with no distance still migrates with the time it has', () {
    final run = LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [LoggedSet(0, 0, sec: 1200)]);

    final result = migrateOutdoorCardio([session([run])]);

    expect(result.runs.single.distanceM, 0);
    expect(result.runs.single.movingSec, 1200, reason: 'la serie dice cuánto duró');
  });
}
