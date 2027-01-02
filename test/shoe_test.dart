import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/shoe.dart';
import 'package:gymmane/runs/analysis/shoe_mileage.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/run_start_sheet.dart';
import 'package:gymmane/screens/shoes_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocation implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast();

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;
}

RunSession _run(String id, {String? shoeId, RunSport sport = RunSport.run, double distanceM = 5000}) =>
    RunSession(
      id: id,
      start: DateTime.utc(2026, 11, 6, 17, 50),
      end: DateTime.utc(2026, 11, 6, 18, 20),
      sport: sport,
      type: RunType.free,
      name: 'Run',
      elapsedSec: 1800,
      movingSec: 1800,
      distanceM: distanceM,
      source: RunSource.gps,
      shoeId: shoeId,
    );

RunSummary _summary(String id,
        {String? shoeId, RunSport sport = RunSport.run, double distanceM = 5000, DateTime? start}) =>
    RunSummary(
      id: id,
      start: start ?? DateTime.utc(2026, 11, 6, 17, 50),
      sport: sport,
      type: RunType.free,
      name: 'Run',
      distanceM: distanceM,
      movingSec: 1800,
      shoeId: shoeId,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    setAppLanguage('en');
    fit.shoes.clear();
    TrainingLog.instance = TrainingLog(
      runs: const [],
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
    );
    RunSetup.reset();
  });

  tearDown(() {
    fit.shoes.clear();
    RunSetup.reset();
    fit.persistNow();
  });

  group('RunningShoe', () {
    test('round-trips through json', () {
      const shoe = RunningShoe(id: 's1', name: 'Pegasus 41', retired: true, retireM: 750000);
      final decoded = RunningShoe.fromJson(shoe.toJson());
      expect(decoded.id, 's1');
      expect(decoded.name, 'Pegasus 41');
      expect(decoded.retired, isTrue);
      expect(decoded.retireM, 750000);
    });

    test('decodes tolerantly', () {
      final decoded = RunningShoe.fromJson({'id': 's2', 'n': '  Nova  ', 'rm': '600000'});
      expect(decoded.name, 'Nova');
      expect(decoded.retired, isFalse);
      expect(decoded.retireM, 600000);
      expect(RunningShoe.fromJson({'id': 's3', 'n': 'X', 'rm': 0}).retireM, isNull);
      expect(RunningShoe.fromJson({'id': 's3', 'n': 'X', 'rm': -5}).retireM, isNull);
    });
  });

  group('RunSession shoe link', () {
    test('round-trips and legacy runs have no shoe', () {
      final run = _run('r1', shoeId: 's1');
      expect(RunSession.fromJson(run.toJson()).shoeId, 's1');
      final legacy = _run('r2').toJson()..remove('shoeId');
      expect(RunSession.fromJson(legacy).shoeId, isNull);
      expect(RunSession.fromJson({...legacy, 'shoeId': ''}).shoeId, isNull);
    });

    test('every copy keeps the shoe unless explicitly replaced', () {
      final run = _run('r1', shoeId: 's1');
      expect(run.withName('Other').shoeId, 's1');
      expect(run.withType(RunType.threshold).shoeId, 's1');
      expect(run.withInterval({'id': 't1'}).shoeId, 's1');
      expect(run.withHr(avgHr: 140, maxHr: 170).shoeId, 's1');
      expect(run.withZoneSec([10, 20]).shoeId, 's1');
      expect(run.withTiming(elapsedSec: 10, movingSec: 9).shoeId, 's1');
      expect(run.withProgrammeSlot(null).shoeId, 's1');
      expect(run.withShoeId('s2').shoeId, 's2');
      expect(run.withShoeId(null).shoeId, isNull);
    });

    test('summary carries the shoe for the in-memory index', () {
      final summary = RunSummary.of(_run('r1', shoeId: 's1'));
      expect(summary.shoeId, 's1');
      expect(RunSummary.fromJson(summary.toJson()).shoeId, 's1');
      expect(RunSummary.fromJson(_summary('r9').toJson()).shoeId, isNull);
    });
  });

  group('mileage', () {
    final runs = [
      _summary('a', shoeId: 's1', distanceM: 10000, start: DateTime.utc(2026, 1, 1)),
      _summary('b', shoeId: 's1', distanceM: 5000, start: DateTime.utc(2026, 2, 1)),
      _summary('c', shoeId: 's2', distanceM: 8000, start: DateTime.utc(2026, 3, 1)),
      _summary('d', shoeId: 's1', sport: RunSport.ride, distanceM: 30000),
      _summary('e', shoeId: 's1', distanceM: 0),
      _summary('f'),
    ];

    test('sums only runs on that shoe', () {
      final mileage = shoeMileageFor('s1', runs);
      expect(mileage.distanceM, 15000);
      expect(mileage.runs, 2);
      expect(mileage.lastRun, DateTime.utc(2026, 2, 1));
      expect(shoeMileageFor('missing', runs).runs, 0);
      expect(shoeMileageFor('missing', runs).lastRun, isNull);
    });

    test('by-id covers every shoe with runs', () {
      final byId = shoeMileageById(runs);
      expect(byId.keys, unorderedEquals(['s1', 's2']));
      expect(byId['s2']!.distanceM, 8000);
      expect(byId['s2']!.runs, 1);
    });
  });

  group('recorder', () {
    test('stamps the shoe on the recorded run and its checkpoint', () async {
      final recorder = RunRecorder(location: _FakeLocation(), shoeId: 's1');
      expect(recorder.snapshot()['shoeId'], 's1');
      final run = await recorder.stop();
      expect(run.shoeId, 's1');
    });

    test('a resumed checkpoint keeps its shoe', () {
      RunSetup.checkpoint = {
        'start': 1700000000000,
        'sport': 'run',
        'type': 'free',
        'shoeId': 's9',
      };
      final recorder = RunSetup.recorder(location: _FakeLocation());
      expect(recorder.shoeId, 's9');
      expect(recorder.snapshot()['shoeId'], 's9');
    });

    test('rides never carry a shoe', () {
      RunSetup.sport = RunSport.ride;
      RunSetup.shoeId = 's1';
      expect(RunSetup.recorder(location: _FakeLocation()).shoeId, isNull);
    });
  });

  group('FitState shoes', () {
    test('add, rename, retire and remove with undo', () {
      expect(fit.addShoe('   '), '');
      expect(fit.shoes, isEmpty);
      final id = fit.addShoe('  Pegasus 41 ');
      expect(fit.shoeById(id)?.name, 'Pegasus 41');
      fit.renameShoe(id, 'Pegasus Trail');
      expect(fit.shoeById(id)?.name, 'Pegasus Trail');
      fit.renameShoe(id, '   ');
      expect(fit.shoeById(id)?.name, 'Pegasus Trail');
      fit.setShoeRetired(id, true);
      expect(fit.shoeById(id)?.retired, isTrue);
      expect(fit.activeShoes, isEmpty);
      final undo = fit.removeShoe(id);
      expect(fit.shoes, isEmpty);
      undo!();
      expect(fit.shoes.single.id, id);
    });

    test('retirement distance converts km to metres and clears at zero', () {
      final id = fit.addShoe('Nova');
      fit.setShoeRetireKm(id, 750);
      expect(fit.shoeById(id)?.retireM, 750000);
      fit.setShoeRetireKm(id, 0);
      expect(fit.shoeById(id)?.retireM, isNull);
      fit.setShoeRetireKm(id, 600);
      fit.setShoeRetireKm(id, null);
      expect(fit.shoeById(id)?.retireM, isNull);
    });

    test('past retirement is derived from logged runs only', () {
      final id = fit.addShoe('Nova');
      fit.setShoeRetireKm(id, 10);
      TrainingLog.instance = TrainingLog(
        runs: [_summary('a', shoeId: id, distanceM: 9999)],
        sessions: () => fit.sessions,
        isCardio: fit.isCardio,
      );
      expect(fit.shoePastRetirement(fit.shoeById(id)!), isFalse);
      TrainingLog.instance = TrainingLog(
        runs: [_summary('a', shoeId: id, distanceM: 10000)],
        sessions: () => fit.sessions,
        isCardio: fit.isCardio,
      );
      expect(fit.shoePastRetirement(fit.shoeById(id)!), isTrue);
      fit.setShoeRetired(id, true);
      expect(fit.shoePastRetirement(fit.shoeById(id)!), isTrue);
    });

    test('default shoe is the most recently used active pair', () {
      final first = fit.addShoe('First');
      final second = fit.addShoe('Second');
      expect(fit.defaultShoeId, first);
      TrainingLog.instance = TrainingLog(
        runs: [
          _summary('a', shoeId: first, start: DateTime.utc(2026, 1, 1)),
          _summary('b', shoeId: second, start: DateTime.utc(2026, 3, 1)),
        ],
        sessions: () => fit.sessions,
        isCardio: fit.isCardio,
      );
      expect(fit.defaultShoeId, second);
      fit.setShoeRetired(second, true);
      expect(fit.defaultShoeId, first);
      fit.setShoeRetired(first, true);
      expect(fit.defaultShoeId, isNull);
    });

    test('shoes survive the store blob round-trip', () async {
      fit.addShoe('Pegasus 41');
      fit.setShoeRetireKm(fit.shoes.single.id, 700);
      fit.setShoeRetired(fit.shoes.single.id, true);
      fit.persistNow();
      final restored = fit.shoes.single.copyWith(name: 'Gone');
      expect(restored.retireM, 700000);
      fit.loadFromStore();
      expect(fit.shoes.single.name, 'Pegasus 41');
      expect(fit.shoes.single.retireM, 700000);
      expect(fit.shoes.single.retired, isTrue);
    });
  });

  testWidgets('shoes screen lists mileage and retirement state', (tester) async {
    final id = fit.addShoe('Pegasus 41');
    fit.setShoeRetireKm(id, 10);
    final retiredId = fit.addShoe('Old Nova');
    fit.setShoeRetired(retiredId, true);
    TrainingLog.instance = TrainingLog(
      runs: [
        _summary('a', shoeId: id, distanceM: 12500, start: DateTime.utc(2026, 2, 1)),
        _summary('b', shoeId: retiredId, distanceM: 400000, start: DateTime.utc(2025, 1, 1)),
      ],
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
    );
    fit.persistNow();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: AnimatedBuilder(
        animation: fit,
        builder: (_, _) => const Scaffold(body: ShoesScreen()),
      ),
    ));
    await tester.pump();
    expect(find.text('Pegasus 41'), findsOneWidget);
    expect(find.text('Old Nova'), findsOneWidget);
    expect(find.textContaining('12.5'), findsOneWidget);
    expect(find.text(t.shoePastRetirement), findsOneWidget);
    expect(find.text(t.shoeRetired), findsOneWidget);
  });

  testWidgets('shoes screen empty state invites the first pair', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: AnimatedBuilder(
        animation: fit,
        builder: (_, _) => const Scaffold(body: ShoesScreen()),
      ),
    ));
    await tester.pump();
    expect(find.text(t.shoeEmptyTitle), findsOneWidget);
    expect(find.text(t.shoeEmptyBody), findsOneWidget);
  });
}
