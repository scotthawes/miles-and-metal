import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/progress_reminder.dart';
import 'package:gymmane/services/train_reminder.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory runsDir;

  RunSession run(String id) => RunSession(
        id: id,
        start: DateTime.now().subtract(const Duration(hours: 2)),
        end: DateTime.now().subtract(const Duration(hours: 1)),
        sport: RunSport.run,
        type: RunType.base,
        name: 'Lunch loop',
        elapsedSec: 3600,
        movingSec: 3500,
        distanceM: 8000,
        source: RunSource.gps,
      );

  LoggedSession session(String exId, {int reps = 10, double weight = 50}) => LoggedSession(
        DateTime.now(),
        1200,
        [
          LoggedExercise(exId, exId, 'chest', [LoggedSet(reps, weight)]),
        ],
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    runsDir = await Directory.systemTemp.createTemp('hybrid_lifecycle');
    RunStore.instance = RunStore.forTesting(runsDir);
    await RunStore.instance.init();
    ProgressReminder.instance.enabled = false;
    TrainReminder.instance.enabled = false;
    await fit.resetAllData();
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      store: RunStore.instance,
    );
  });

  tearDown(() async {
    RunStore.instance = RunStore();
    if (runsDir.existsSync()) await runsDir.delete(recursive: true);
  });

  test('clearWorkouts clears both kinds and keeps the checkpoint', () async {
    final strength = session(fit.allExercises.first.id);
    fit.sessions.add(strength);
    await RunStore.instance.save(run('r1'));
    await RunStore.instance.saveCheckpoint({'start': 1});
    await TrainingLog.instance.hydrate();

    await fit.clearWorkouts();

    expect(fit.sessions, isEmpty);
    expect(TrainingLog.instance.runs, isEmpty);
    expect(await RunStore.instance.list(), isEmpty);
    expect(await RunStore.instance.readCheckpoint(), isNotNull);
  });

  test('resetAllData clears runs, checkpoint and the outdoor marker', () async {
    fit.sessions.add(session(fit.allExercises.first.id));
    await RunStore.instance.save(run('r1'));
    await RunStore.instance.saveCheckpoint({'start': 1});
    await TrainingLog.instance.hydrate();
    Store.instance.setNote('runsMigratedV1', '1');

    await fit.resetAllData();

    expect(fit.sessions, isEmpty);
    expect(TrainingLog.instance.runs, isEmpty);
    expect(await RunStore.instance.list(), isEmpty);
    expect(await RunStore.instance.readCheckpoint(), isNull);
    expect(Store.instance.note('runsMigratedV1'), isNull);
  });

  test('an all-cardio session is not counted as lifting sets or records', () async {
    final cardio = fit.allExercises.firstWhere((e) => fit.isCardio(e.id));
    final strength = fit.allExercises.firstWhere((e) => !fit.isCardio(e.id) && !fit.isTimed(e.id));
    fit.sessions.add(session(cardio.id, reps: 10, weight: 40));
    fit.sessions.add(session(strength.id, reps: 10, weight: 50));

    expect(fit.totalSets, 1);
    expect(fit.personalRecords.where((r) => r.id == cardio.id), isEmpty);
    expect(fit.personalRecords.where((r) => r.id == strength.id), isNotEmpty);
  });

  test('CSV exports stay per kind', () async {
    final cardio = fit.allExercises.firstWhere((e) => fit.isCardio(e.id));
    final strength = fit.allExercises.firstWhere((e) => !fit.isCardio(e.id) && !fit.isTimed(e.id));
    fit.sessions.add(session(cardio.id));
    fit.sessions.add(session(strength.id));
    await RunStore.instance.save(run('r1'));
    await TrainingLog.instance.hydrate();

    final workouts = fit.exportCsv();
    expect(workouts, isNot(contains(cardio.name)));
    expect(workouts, contains(strength.id));
    final runs = fit.exportRunsCsv();
    expect(runs, contains('Lunch loop'));
    expect(runs.split('\n').first, contains('distance_km'));
  });

  test('a run changes the repository digest and gives the body timeline a window', () async {
    final before = TrainingLog.instance.digest;
    await RunStore.instance.save(run('r1'));
    await TrainingLog.instance.hydrate();

    expect(TrainingLog.instance.digest, isNot(before));
    expect(TrainingLog.instance.digest, contains('r1'));
    expect(fit.bodyWindows, hasLength(1));
    expect(fit.bodyWindows.single.sessions, 1);
  });

}
