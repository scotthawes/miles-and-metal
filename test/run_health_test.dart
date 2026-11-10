import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('gymmane/health');
  final calls = <MethodCall>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.hcWrite = true;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        calls.add(call);
        return true;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  RunSession run({
    RunSource source = RunSource.gps,
    RunSport sport = RunSport.run,
    String? migratedFrom,
    String? hcRecordId,
  }) =>
      RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 10, 7),
        end: DateTime.utc(2026, 11, 10, 7, 30),
        sport: sport,
        type: RunType.free,
        name: 'Morning',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: source,
        migratedFrom: migratedFrom,
        hcRecordId: hcRecordId,
      );

  test('a saved run writes a session and a distance', () async {
    final saved = await fit.healthSaveRun(run());

    expect(calls.single.method, 'writeRun');
    final args = calls.single.arguments as Map;
    expect(args['distance'], 5000.0);
    expect(args['type'], 'running');
    expect(args['manual'], false);
    expect(saved.hcRecordId, 'gymmane-run-${run().start.millisecondsSinceEpoch}');
  });

  test('a treadmill run is written as treadmill and manual', () async {
    await fit.healthSaveRun(run(source: RunSource.manual));

    final args = calls.single.arguments as Map;
    expect(args['type'], 'treadmill');
    expect(args['manual'], true);
  });

  test('a run already written is not written again', () async {
    final first = await fit.healthSaveRun(run());
    final second = await fit.healthSaveRun(first);

    expect(calls, hasLength(1));
    expect(second.hcRecordId, first.hcRecordId);
  });

  test('a migrated run is not written', () async {
    await fit.healthSaveRun(run(migratedFrom: 'outdoor-cardio'));

    expect(calls, isEmpty);
  });

  test('write-back off means no call', () async {
    fit.hcWrite = false;

    final saved = await fit.healthSaveRun(run());

    expect(calls, isEmpty);
    expect(saved.hcRecordId, isNull);
  });

  test('an edit rewrites with the stored id instead of a second run', () async {
    final saved = await fit.healthSaveRun(run());
    calls.clear();

    final back = await fit.healthSaveRun(saved.withName('Renamed'), update: true);

    expect(calls.single.method, 'writeRun');
    expect((calls.single.arguments as Map)['id'], saved.hcRecordId);
    expect((calls.single.arguments as Map)['title'], 'Renamed');
    expect(back.hcRecordId, saved.hcRecordId);
  });

  test('deleting a written run removes its record', () async {
    final saved = await fit.healthSaveRun(run());
    calls.clear();

    await fit.healthForgetRun(saved);

    expect(calls.single.method, 'deleteRun');
    expect((calls.single.arguments as Map)['id'], saved.hcRecordId);
  });
}
