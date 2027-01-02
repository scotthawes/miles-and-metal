import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/run_detail_screen.dart';
import 'package:gymmane/runs/ui/run_hr_chart.dart';
import 'package:gymmane/runs/ui/run_list_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late RunStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
    dir = await Directory.systemTemp.createTemp('run_detail');
    store = RunStore.forTesting(dir);
    await store.init();
    RunStore.instance = store;
    TrainingLog.instance = TrainingLog(
      store: store,
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
    );
    fit.activeRunId = null;
  });

  tearDown(() async {
    RunStore.instance = RunStore();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  RunSession treadmill() => RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 6, 17, 50),
        end: DateTime.utc(2026, 11, 6, 18, 20),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Treadmill Test',
        elapsedSec: 1200,
        movingSec: 1080,
        distanceM: 3000,
        source: RunSource.manual,
        splits: const [
          RunSplit(startMs: 0, distM: 1000, durSec: 360),
          RunSplit(startMs: 360000, distM: 1000, durSec: 350),
          RunSplit(startMs: 710000, distM: 1000, durSec: 370),
        ],
        laps: const [RunLap(startMs: 400000, distM: 1200, manual: true)],
      );

  RunSession heartRun({bool storedZones = true}) => RunSession(
        id: 'run-hr',
        start: DateTime.utc(2026, 11, 6, 7),
        end: DateTime.utc(2026, 11, 6, 7, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Hills',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        avgHr: 150,
        maxHr: 178,
        route: [
          for (var i = 0; i < 6; i++) GeoPoint(51.5 + i * 0.0001, -0.12, 10.0 + i * 4, i * 60000),
        ],
        hr: [for (var i = 0; i < 6; i++) HrSample(i * 5000, 130 + i * 8)],
        splits: const [
          RunSplit(startMs: 0, distM: 1000, durSec: 600),
          RunSplit(startMs: 600000, distM: 1000, durSec: 600),
        ],
        zoneSec: storedZones ? const [60, 300, 600, 500, 240] : const [],
      );

  RunSession cadenceRun() => RunSession(
        id: 'run-cad',
        start: DateTime.utc(2026, 11, 6, 7),
        end: DateTime.utc(2026, 11, 6, 7, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Tempo',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        avgCadence: 178,
        maxCadence: 190,
        cadence: const [
          CadenceSample(0, 170),
          CadenceSample(60000, 180),
          CadenceSample(600000, 186),
          CadenceSample(660000, 190),
        ],
        splits: const [
          RunSplit(startMs: 0, distM: 1000, durSec: 600),
          RunSplit(startMs: 600000, distM: 1000, durSec: 600),
        ],
      );

  Widget page(Widget child) => MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child));

  testWidgets('a treadmill run shows its stats, splits and laps', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: treadmill())));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('3.00 km'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('1.00 km'), findsNWidgets(3));
    expect(find.text('6:00'), findsWidgets);
    expect(find.text('1.20 km'), findsOneWidget);
  });

  testWidgets('a run with a route draws it', (tester) async {
    final routed = RunSession(
      id: 'run-2',
      start: DateTime.utc(2026, 11, 6, 7),
      end: DateTime.utc(2026, 11, 6, 7, 30),
      sport: RunSport.run,
      type: RunType.free,
      name: '',
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: 5000,
      source: RunSource.gps,
      route: [
        for (var i = 0; i < 40; i++) GeoPoint(51.5 + i * 0.0001, -0.12, null, i * 1000),
      ],
    );

    await tester.pumpWidget(page(RunDetailScreen(seed: routed)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('5.00 km'), findsOneWidget);
  });

  testWidgets('a run with heart rate shows the chart, the zones and the climb', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: heartRun())));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RunHrChart), findsOneWidget);
    expect(find.text(t.hrZones.toUpperCase()), findsOneWidget);
    for (var zone = 1; zone <= 5; zone++) {
      expect(find.text(t.hrZoneShort(zone)), findsOneWidget);
    }
    expect(find.text('${t.hrTitle} · 150 ${t.hrBpm} · ${t.hrMaxShort(178)}'), findsOneWidget);
    expect(find.text('${t.healthElevation} · 20 ${t.runM}'), findsOneWidget);
    expect(find.text('1.00 ${t.runKm} · 150 ${t.hrBpm}'), findsOneWidget);
  });

  testWidgets('a run with cadence shows it in the stats and per split', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: cadenceRun())));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
        find.text('${t.runCadence} · 178 ${t.runCadenceSpm} · ${t.runCadenceMaxShort(190)}'), findsOneWidget);
    expect(find.text('1.00 ${t.runKm} · 175 ${t.runCadenceSpm}'), findsOneWidget);
    expect(find.text('1.00 ${t.runKm} · 188 ${t.runCadenceSpm}'), findsOneWidget);
  });

  testWidgets('a ride shows its cadence in revolutions per minute', (tester) async {
    final ride = cadenceRun();
    final rideRun = RunSession(
      id: ride.id,
      start: ride.start,
      end: ride.end,
      sport: RunSport.ride,
      type: ride.type,
      name: ride.name,
      elapsedSec: ride.elapsedSec,
      movingSec: ride.movingSec,
      distanceM: ride.distanceM,
      source: ride.source,
      avgCadence: 92,
      maxCadence: 105,
    );

    await tester.pumpWidget(page(RunDetailScreen(seed: rideRun)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
        find.text('${t.runCadence} · 92 ${t.runCadenceRpm} · ${t.runCadenceMaxShort(105)}'), findsOneWidget);
  });

  testWidgets('a run without cadence shows no cadence line', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: treadmill())));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining(t.runCadence), findsNothing);
  });

  testWidgets('the edit sheet saves the cadence the user typed', (tester) async {
    RunSession? edited;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => edited = await showRunEditSheet(context, treadmill()),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '176');
    await tester.tap(find.text(t.save));
    await tester.pumpAndSettle();

    expect(edited?.avgCadence, 176);
  });

  testWidgets('samples without stored zone time still draw the bars', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: heartRun(storedZones: false))));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RunZoneBars), findsOneWidget);
    expect(find.text(t.hrZoneShort(1)), findsOneWidget);
  });

  testWidgets('a run without heart rate shows none of the heart-rate sections', (tester) async {
    await tester.pumpWidget(page(RunDetailScreen(seed: treadmill())));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RunHrChart), findsNothing);
    expect(find.byType(RunZoneBars), findsNothing);
    expect(find.text(t.hrZones.toUpperCase()), findsNothing);
  });

  testWidgets('a run with an interval shows planned and actual per step', (tester) async {
    final intervalRun = RunSession(
      id: 'run-interval',
      start: DateTime.utc(2026, 11, 6, 7),
      end: DateTime.utc(2026, 11, 6, 7, 30),
      sport: RunSport.run,
      type: RunType.free,
      name: '4 x 4',
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: 5000,
      source: RunSource.gps,
      interval: const {
        'templateId': 'tpl',
        'steps': [
          {'kind': 'warmup', 'plannedSec': 600, 'actualSec': 600},
          {'kind': 'work', 'plannedSec': 300, 'actualSec': 280, 'zone': 4},
        ],
      },
    );

    await tester.pumpWidget(page(RunDetailScreen(seed: intervalRun)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(t.intervalTitle.toUpperCase()), findsOneWidget);
    expect(find.text('4:40'), findsOneWidget);
    expect(find.text(t.intervalWork), findsOneWidget);
  });

  testWidgets('deleting a run removes it from the store', (tester) async {
    await tester.runAsync(() => store.save(treadmill()));
    await tester.pumpWidget(page(RunDetailScreen(seed: treadmill())));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byIcon(PhosphorIconsRegular.trash));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump();
    }

    expect(await tester.runAsync(() => store.load('run-1')), isNull);
  });

  test('deleting then saving the same run is the undo', () async {
    final run = treadmill();
    await store.save(run);
    await store.delete(run.id);
    expect(await store.load(run.id), isNull);

    await store.save(run);
    expect((await store.load(run.id))?.name, 'Treadmill Test');
  });

  testWidgets('the list shows saved runs and says so when there are none', (tester) async {
    await tester.pumpWidget(page(const RunListScreen(seed: [])));
    await tester.pump();

    expect(find.text(t.runsEmpty), findsOneWidget);

    await tester.pumpWidget(
      page(RunListScreen(key: const ValueKey('filled'), seed: [RunSummary.of(treadmill())])),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Treadmill Test'), findsOneWidget);
    expect(find.textContaining('3.00 ${t.runKm}'), findsOneWidget);
  });

  test('a corrupt run file does not break the list', () async {
    await store.save(treadmill());
    File('${dir.path}/broken.json').writeAsStringSync('{ this is not json');
    File('${dir.path}/index.json').deleteSync();

    final runs = await store.list();

    expect(runs.map((r) => r.id), contains('run-1'));
  });
}
