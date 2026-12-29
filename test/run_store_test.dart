import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

void main() {
  late Directory dir;
  late RunStore store;

  RunSession run(String id, {String name = 'Run', double km = 5, DateTime? at}) => RunSession(
        id: id,
        start: at ?? DateTime.utc(2026, 11, 5, 7),
        end: (at ?? DateTime.utc(2026, 11, 5, 7)).add(const Duration(minutes: 30)),
        sport: RunSport.run,
        type: RunType.base,
        name: name,
        elapsedSec: 1800,
        movingSec: 1780,
        distanceM: km * 1000,
        source: RunSource.gps,
        avgHr: 148,
      );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('runs_test');
    store = RunStore.forTesting(dir);
    await store.init();
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  test('a saved run can be loaded back identical', () async {
    final original = run('a1');

    await store.save(original);

    final loaded = await store.load('a1');
    expect(loaded, isNotNull);
    expect(loaded!.toJson(), original.toJson());
    expect(File('${dir.path}/a1.json').existsSync(), isTrue);
    expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
  });

  test('saving the same id twice keeps one file and the latest content', () async {
    await store.save(run('a1', name: 'first'));
    await store.save(run('a1', name: 'second'));

    final loaded = await store.load('a1');
    expect(loaded!.name, 'second');
    expect(dir.listSync().whereType<File>().where((f) => f.path.endsWith('a1.json')), hasLength(1));
  });

  test('loading a run that does not exist returns null', () async {
    expect(await store.load('nope'), isNull);
  });

  test('list returns runs newest first with their summary fields', () async {
    await store.save(run('old', name: 'Old', at: DateTime.utc(2026, 11, 1, 7)));
    await store.save(run('new', name: 'New', km: 21.1, at: DateTime.utc(2026, 11, 5, 7)));

    final runs = await store.list();

    expect(runs.map((r) => r.id), ['new', 'old']);
    expect(runs.first.name, 'New');
    expect(runs.first.distanceM, closeTo(21100, 0.001));
    expect(runs.first.sport, RunSport.run);
    expect(runs.first.type, RunType.base);
  });

  test('deleting a run removes it from disk and from the list', () async {
    await store.save(run('a1'));

    await store.delete('a1');

    expect(await store.load('a1'), isNull);
    expect(await store.list(), isEmpty);
    expect(File('${dir.path}/a1.json').existsSync(), isFalse);
  });

  test('a full hour of GPS and heart rate round-trips without loss', () async {
    final points = [
      for (var i = 0; i < 3600; i++)
        GeoPoint(51.5 + i * 0.00001, -0.12, 10.0 + (i % 5), 1762349523000 + i * 1000),
    ];
    final samples = [
      for (var i = 0; i < 3600; i++) HrSample(1762349523000 + i * 1000, 120 + (i % 40)),
    ];
    await store.save(RunSession(
      id: 'hour',
      start: DateTime.utc(2026, 11, 5, 7),
      end: DateTime.utc(2026, 11, 5, 8),
      sport: RunSport.run,
      type: RunType.base,
      name: 'Hour',
      elapsedSec: 3600,
      movingSec: 3600,
      distanceM: 12000,
      source: RunSource.gps,
      route: points,
      hr: samples,
    ));

    final loaded = await store.load('hour');

    expect(loaded!.route, hasLength(3600));
    expect(loaded.route.last.ms, points.last.ms);
    expect(loaded.route.last.eleM, closeTo(points.last.eleM!, 1e-9));
    expect(loaded.hr, hasLength(3600));
    expect(loaded.hr.last.bpm, samples.last.bpm);
  });

  test('a corrupt index is rebuilt from the run files', () async {
    await store.save(run('a1'));
    await store.save(run('b2'));
    File('${dir.path}/index.json').writeAsStringSync('{not json');

    final fresh = RunStore.forTesting(dir);
    await fresh.init();

    expect((await fresh.list()).map((r) => r.id).toSet(), {'a1', 'b2'});
    expect(File('${dir.path}/index.json').readAsStringSync(), contains('a1'));
  });

  test('a corrupt run file is skipped and does not break the list', () async {
    await store.save(run('good'));
    File('${dir.path}/broken.json').writeAsStringSync('{"v":1');
    File('${dir.path}/index.json').deleteSync();

    final fresh = RunStore.forTesting(dir);
    await fresh.init();

    expect((await fresh.list()).map((r) => r.id), ['good']);
  });
}
