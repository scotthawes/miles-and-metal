import 'dart:convert';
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

  // The index decodes as JSON but one entry inside it does not decode as a
  // RunSummary. list() builds the summaries in one list comprehension, so a
  // single bad entry throws the whole read and it falls back to
  // rebuildIndex(): the index is discarded wholesale (good entries are not
  // salvaged from it) and rebuilt by rescanning the run files.

  Future<void> rewriteIndex(void Function(List<dynamic> runs) mutate) async {
    final file = File('${dir.path}/index.json');
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    mutate(decoded['runs'] as List<dynamic>);
    file.writeAsStringSync(jsonEncode(decoded));
  }

  Future<RunStore> freshStore() async {
    final fresh = RunStore.forTesting(dir);
    await fresh.init();
    return fresh;
  }

  test('an index entry with a non-string id rebuilds the whole index', () async {
    await store.save(run('a1', name: 'Real name'));
    await store.save(run('b2'));
    await rewriteIndex((runs) {
      runs[0]['id'] = 42;
      runs[1]['name'] = 'Stale name'; // proves the rescan, not index salvage
    });

    final fresh = await freshStore();
    final listed = await fresh.list();

    expect(listed.map((r) => r.id).toSet(), {'a1', 'b2'});
    expect(listed.singleWhere((r) => r.id == 'a1').name, 'Real name');
    // The rewritten index is valid again and carries the file's data.
    final rewritten = jsonDecode(File('${dir.path}/index.json').readAsStringSync()) as Map;
    final entries = rewritten['runs'] as List;
    expect(entries, hasLength(2));
    expect(entries.map((e) => (e as Map)['name']), contains('Real name'));
  });

  test('an index entry with an unparseable start rebuilds the whole index', () async {
    await store.save(run('a1'));
    await store.save(run('b2'));
    await rewriteIndex((runs) => runs[1]['start'] = 'not-a-date');

    final fresh = await freshStore();

    expect((await fresh.list()).map((r) => r.id).toSet(), {'a1', 'b2'});
  });

  test('a non-object entry inside the index rebuilds the whole index', () async {
    await store.save(run('a1'));
    await store.save(run('b2'));
    await rewriteIndex((runs) => runs.add('junk'));

    final fresh = await freshStore();

    expect((await fresh.list()).map((r) => r.id).toSet(), {'a1', 'b2'});
  });

  test('a phantom index entry does not survive a rebuild', () async {
    await store.save(run('a1'));
    await rewriteIndex((runs) {
      runs[0]['id'] = 42; // corrupt entry forces the rebuild path
      runs.add({
        'id': 'ghost',
        'start': DateTime.utc(2026, 11, 6, 7).toIso8601String(),
        'sport': 'run',
        'type': 'base',
        'name': 'No file behind me',
        'distanceM': 1000,
        'movingSec': 300,
      });
    });

    final fresh = await freshStore();

    expect((await fresh.list()).map((r) => r.id), ['a1']);
  });

  test('the checkpoint file is never listed as a run', () async {
    await store.save(run('real'));
    await store.saveCheckpoint(run('real').toJson());

    expect((await store.list()).map((r) => r.id), ['real']);
    expect((await store.rebuildIndex()).map((r) => r.id), ['real']);
  });

  test('keepOnly quarantines an unparseable run file instead of deleting it', () async {
    await store.save(run('kept'));
    await store.save(run('dropped'));
    File('${dir.path}/legacy.json').writeAsStringSync('{"v":0,"id":"legacy","start":');

    await store.keepOnly({'kept'});

    expect(File('${dir.path}/kept.json').existsSync(), isTrue);
    expect(File('${dir.path}/dropped.json').existsSync(), isFalse,
        reason: 'a parseable run outside the keep set is still deleted');
    expect(File('${dir.path}/legacy.json').existsSync(), isFalse);
    final quarantined = File('${dir.path}/legacy.json.quarantine');
    expect(quarantined.existsSync(), isTrue, reason: 'bytes preserved, not deleted');
    expect(quarantined.readAsStringSync(), contains('"legacy"'));
    await store.rebuildIndex(); // what the backup-restore flow does next
    expect((await store.list()).map((r) => r.id), ['kept'],
        reason: 'quarantined files stay out of the list');
  });

  test('keepOnly deletes nothing when the unparseable file is the only other', () async {
    File('${dir.path}/mine.json').writeAsStringSync('not json at all');

    await store.keepOnly({});

    expect(File('${dir.path}/mine.json.quarantine').existsSync(), isTrue);
    expect(File('${dir.path}/mine.json').existsSync(), isFalse);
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
