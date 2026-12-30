import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  LoggedExercise cardio() =>
      LoggedExercise('outdoor-run', 'Outdoor Run', 'quads', [LoggedSet(0, 0, km: 5)]);
  LoggedExercise bench() => LoggedExercise('bench-press', 'Bench Press', 'chest', [LoggedSet(5, 100)]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    dir = await Directory.systemTemp.createTemp('runs_once');
    RunStore.instance = RunStore.forTesting(dir);
    await RunStore.instance.init();
    fit.resetAllData();
    Store.instance.setNote('runsMigratedV1', '');
  });

  tearDown(() async {
    RunStore.instance = RunStore();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('the first call moves outdoor cardio into runs and strips it from sessions', () async {
    fit.sessions.add(LoggedSession(DateTime(2026, 11, 5, 8, 30), 2700, [cardio(), bench()]));

    await fit.migrateOutdoorCardioOnce();

    expect(fit.sessions.single.exercises.map((e) => e.id), ['bench-press']);
    final runs = await RunStore.instance.list();
    expect(runs.single.name, 'Outdoor Run');
    expect(runs.single.distanceM, closeTo(5000, 0.001));
    expect(Store.instance.note('runsMigratedV1'), '1');
  });

  test('a second call does nothing, even if a new session appeared', () async {
    fit.sessions.add(LoggedSession(DateTime(2026, 11, 5, 8, 30), 2700, [cardio()]));
    await fit.migrateOutdoorCardioOnce();

    fit.sessions.add(LoggedSession(DateTime(2026, 11, 6, 8, 30), 2700, [cardio()]));
    await fit.migrateOutdoorCardioOnce();

    expect(fit.sessions, hasLength(1));
    expect(await RunStore.instance.list(), hasLength(1));
  });

  test('a failed run save keeps the cardio sessions and does not set the flag', () async {
    // A store whose directory is a plain file: every save fails.
    final bogus = File('${dir.path}/not-a-directory');
    bogus.writeAsStringSync('x');
    RunStore.instance = RunStore.forTesting(Directory(bogus.path));
    try {
      await RunStore.instance.init();
    } catch (_) {
      // The store is unusable, which is exactly the outage being simulated;
      // save() handles it internally and reports failure.
    }
    fit.sessions.add(LoggedSession(DateTime(2026, 11, 5, 8, 30), 2700, [cardio(), bench()]));

    await fit.migrateOutdoorCardioOnce();

    expect(fit.sessions.single.exercises.map((e) => e.id), ['outdoor-run', 'bench-press'],
        reason: 'nothing is dropped until its run is actually saved');
    expect(Store.instance.note('runsMigratedV1'), isNot('1'), reason: 'retried on a later launch');
  });

  test('a store already flagged as migrated is left untouched', () async {
    Store.instance.setNote('runsMigratedV1', '1');
    fit.sessions.add(LoggedSession(DateTime(2026, 11, 5, 8, 30), 2700, [cardio()]));

    await fit.migrateOutdoorCardioOnce();

    expect(fit.sessions.single.exercises.map((e) => e.id), ['outdoor-run']);
    expect(await RunStore.instance.list(), isEmpty);
  });
}
