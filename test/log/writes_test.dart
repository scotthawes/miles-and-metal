import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

void main() {
  late Directory dir;
  late RunStore store;
  late TrainingLog log;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('log_writes');
    store = RunStore.forTesting(dir);
    await store.init();
    log = TrainingLog(store: store, sessions: () => const [], isCardio: (_) => false);
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  RunSession run({
    String id = 'run-1',
    DateTime? start,
    double meters = 5000,
  }) {
    final began = start ?? DateTime(2026, 11, 6, 7);
    return RunSession(
      id: id,
      start: began,
      end: began.add(const Duration(minutes: 30)),
      sport: RunSport.run,
      type: RunType.free,
      name: 'Morning',
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: meters,
      source: RunSource.gps,
    );
  }

  test('saving a run adds it to the cache and notifies once', () async {
    var notifications = 0;
    log.addListener(() => notifications++);

    expect(await log.saveRun(run()), isTrue);

    expect(log.runs.map((summary) => summary.id), ['run-1']);
    expect(log.activitiesOn(DateTime(2026, 11, 6)).single, isA<CardioEntry>());
    expect(notifications, 1);
    expect((await store.list()).single.id, 'run-1');
  });

  test('a second run at the same start with a different id is rejected', () async {
    expect(await log.saveRun(run(id: 'a')), isTrue);
    var notifications = 0;
    log.addListener(() => notifications++);

    expect(await log.saveRun(run(id: 'b')), isFalse);

    expect(log.runs.map((summary) => summary.id), ['a']);
    expect(notifications, 0);
    expect((await store.list()).map((summary) => summary.id), ['a']);
  });

  test('editing the same run replaces it in the cache', () async {
    expect(await log.saveRun(run(id: 'a', meters: 5000)), isTrue);
    expect(await log.saveRun(run(id: 'a', meters: 8000)), isTrue);

    expect(log.runs.single.distanceM, 8000);
    expect((await store.list()).single.distanceM, 8000);
  });

  test('deleting a run removes it and notifies once', () async {
    await log.saveRun(run());
    var notifications = 0;
    log.addListener(() => notifications++);

    expect(await log.deleteRun('run-1'), isTrue);

    expect(log.runs, isEmpty);
    expect(notifications, 1);
    expect(await store.list(), isEmpty);
  });

  test('a log with no store cannot write', () async {
    final bare = TrainingLog();

    expect(await bare.saveRun(run()), isFalse);
    expect(await bare.deleteRun('run-1'), isFalse);
  });

  test('session writes are delegated to the session adapter', () {
    final saved = <LoggedSession>[];
    final deleted = <LoggedSession>[];
    final delegate = TrainingLog(
      sessions: () => const [],
      saveSession: saved.add,
      deleteSession: deleted.add,
    );
    final entry = LoggedSession(
      DateTime(2026, 11, 6, 18),
      1800,
      [
        LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60)]),
      ],
    );

    delegate.saveSession(entry);
    delegate.deleteSession(entry);

    expect(saved, [entry]);
    expect(deleted, [entry]);
  });

  test('malformed session writes are rejected and do not notify', () {
    final saved = <LoggedSession>[];
    final existing = LoggedSession(
      DateTime(2026, 11, 6, 18),
      1800,
      [LoggedExercise('bench', 'Bench', 'chest', [LoggedSet(8, 60)])],
    );
    final log = TrainingLog(
      sessions: () => [existing],
      saveSession: saved.add,
    );
    final clash = LoggedSession(
      existing.date,
      existing.durationSec,
      [LoggedExercise('squat', 'Squat', 'quads', [LoggedSet(8, 80)])],
    );
    expect(log.saveSession(clash), isFalse);
    expect(saved, isEmpty);
    expect(log.saveSession(existing), isTrue);
    expect(saved, [existing]);
  });

  test('a failed store save leaves the cache untouched', () async {
    final failing = _FailingStore();
    final log = TrainingLog(store: failing, sessions: () => const [], isCardio: (_) => false);
    expect(await log.saveRun(run()), isFalse);
    expect(log.runs, isEmpty);
    expect(await log.deleteRun('run-1'), isFalse);
    expect(log.runs, isEmpty);
  });
}

class _FailingStore extends RunStore {
  @override
  Future<bool> save(RunSession run) async => false;

  @override
  Future<bool> delete(String id) async => false;
}
