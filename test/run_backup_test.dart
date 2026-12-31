import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/backup_zip.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/media_store.dart';
import 'package:gymmane/services/progress_reminder.dart';
import 'package:gymmane/services/train_reminder.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory runsDir;
  late Directory mediaDir;

  RunSession run(String id, {String name = 'Run'}) => RunSession(
        id: id,
        start: DateTime.utc(2026, 11, 5, 7),
        end: DateTime.utc(2026, 11, 5, 7, 45),
        sport: RunSport.run,
        type: RunType.base,
        name: name,
        elapsedSec: 2700,
        movingSec: 2650,
        distanceM: 5000,
        source: RunSource.gps,
        route: const [GeoPoint(51.5, -0.12, 10, 1762349523000)],
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    runsDir = await Directory.systemTemp.createTemp('runs_backup');
    mediaDir = await Directory.systemTemp.createTemp('runs_backup_media');
    RunStore.instance = RunStore.forTesting(runsDir);
    await RunStore.instance.init();
    MediaStore.directory = mediaDir.path;
    ProgressReminder.instance.enabled = false;
    TrainReminder.instance.enabled = false;
    fit.resetAllData();
  });

  tearDown(() async {
    MediaStore.directory = null;
    RunStore.instance = RunStore();
    for (final dir in [runsDir, mediaDir]) {
      if (dir.existsSync()) await dir.delete(recursive: true);
    }
  });

  test('runs travel in the backup zip and come back', () async {
    await RunStore.instance.save(run('r1', name: 'Park loop'));

    final zip = await buildBackupZip();

    for (final entry in runsDir.listSync()) {
      entry.deleteSync(recursive: true);
    }
    await RunStore.instance.init();
    expect(await RunStore.instance.list(), isEmpty);

    expect(await restoreBackupZip(zip), isTrue);

    final runs = await RunStore.instance.list();
    expect(runs.map((r) => r.name), ['Park loop']);
    expect((await RunStore.instance.load('r1'))!.distanceM, closeTo(5000, 0.001));
  });

  test('restoring a run-aware backup with no runs clears the run history', () async {
    final zip = await buildBackupZip();

    await RunStore.instance.save(run('kept', name: 'Kept'));

    expect(await restoreBackupZip(zip), isTrue);
    expect(await RunStore.instance.list(), isEmpty);
  });

  test('drifted backup fields do not abort the restore after state is applied', () async {
    await RunStore.instance.save(run('r1', name: 'Park loop'));
    final zip = await buildBackupZip();
    final archive = ZipDecoder().decodeBytes(zip);
    final out = Archive();
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final bytes = f.readBytes() ?? const <int>[];
      if (f.name == kBackupJsonEntry) {
        final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        data['alarmSound'] = 123;
        data['alarmSoundName'] = true;
        data['media'] = <Object?>[];
        data['noteMedia'] = 'not-a-map';
        final encoded = utf8.encode(jsonEncode(data));
        out.addFile(ArchiveFile.noCompress(f.name, encoded.length, encoded));
      } else {
        out.addFile(ArchiveFile.noCompress(f.name, bytes.length, bytes));
      }
    }
    final drifted = Uint8List.fromList(ZipEncoder().encode(out));

    for (final entry in runsDir.listSync()) {
      entry.deleteSync(recursive: true);
    }
    await RunStore.instance.init();

    expect(await restoreBackupZip(drifted), isTrue,
        reason: 'drifted fields are ignored, not fatal mid-restore');
    expect((await RunStore.instance.load('r1'))!.name, 'Park loop',
        reason: 'runs still restore');
  });

  test('a zip with only run files is not mistaken for a backup', () async {
    await RunStore.instance.save(run('kept', name: 'Kept'));
    final out = Archive();
    final runBytes = utf8.encode(jsonEncode(run('r1').toJson()));
    out.addFile(ArchiveFile.noCompress('runs/r1.json', runBytes.length, runBytes));
    final runsOnly = Uint8List.fromList(ZipEncoder().encode(out));

    expect(await restoreBackupZip(runsOnly), isFalse);
    expect((await RunStore.instance.list()).map((r) => r.id), ['kept'],
        reason: 'current runs are untouched');
  });

  test('a legacy-format run in the backup is salvaged, local junk is quarantined', () async {
    await RunStore.instance.save(run('r1', name: 'Park loop'));
    final zip = await buildBackupZip();
    final archive = ZipDecoder().decodeBytes(zip);
    final out = Archive();
    for (final f in archive.files) {
      if (!f.isFile) continue;
      if (f.name == 'runs/r1.json') {
        // Older-format shape: numeric strings, no splits/laps keys.
        final legacy = utf8.encode(jsonEncode({
          'id': 'r1',
          'start': '2026-11-05T07:00:00.000Z',
          'end': '2026-11-05T07:45:00.000Z',
          'sport': 'run',
          'type': 'base',
          'name': 'Park loop',
          'elapsedSec': '2700',
          'movingSec': '2650',
          'distanceM': '5000',
          'source': 'gps',
          'avgHr': '148',
        }));
        out.addFile(ArchiveFile.noCompress(f.name, legacy.length, legacy));
      } else {
        final bytes = f.readBytes() ?? const <int>[];
        out.addFile(ArchiveFile.noCompress(f.name, bytes.length, bytes));
      }
    }
    final legacyZip = Uint8List.fromList(ZipEncoder().encode(out));

    // A local run the backup does not know about, plus unreadable bytes.
    await RunStore.instance.save(run('local-only'));
    File('${runsDir.path}/mystery.json').writeAsStringSync('{"v":0,"id":"mystery"');

    expect(await restoreBackupZip(legacyZip), isTrue);

    final salvaged = await RunStore.instance.load('r1');
    expect(salvaged, isNotNull, reason: 'the legacy file decodes with defaults');
    expect(salvaged!.distanceM, closeTo(5000, 0.001));
    expect(salvaged.avgHr, 148);
    expect(File('${runsDir.path}/local-only.json').existsSync(), isFalse,
        reason: 'a parseable run outside the backup is still cleared');
    expect(File('${runsDir.path}/mystery.json').existsSync(), isFalse);
    expect(File('${runsDir.path}/mystery.json.quarantine').existsSync(), isTrue,
        reason: 'unreadable bytes are preserved, never deleted');
  });

  test('restoring an old backup without the marker keeps current runs', () async {
    final zip = await buildBackupZip();
    final archive = ZipDecoder().decodeBytes(zip);
    final out = Archive();
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final bytes = f.readBytes() ?? const <int>[];
      if (f.name == kBackupJsonEntry) {
        final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        data.remove('runsIncluded');
        final encoded = utf8.encode(jsonEncode(data));
        out.addFile(ArchiveFile.noCompress(f.name, encoded.length, encoded));
      } else {
        out.addFile(ArchiveFile.noCompress(f.name, bytes.length, bytes));
      }
    }
    final old = Uint8List.fromList(ZipEncoder().encode(out));

    await RunStore.instance.save(run('kept', name: 'Kept'));

    expect(await restoreBackupZip(old), isTrue);
    expect((await RunStore.instance.list()).map((r) => r.id), ['kept']);
  });
}
