import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/analysis/best_efforts.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/run_detail_screen.dart';
import 'package:gymmane/runs/ui/run_list_screen.dart';
import 'package:gymmane/theme/app_theme.dart';

RunSession makeRun({
  String id = 'run-1',
  DateTime? start,
  RunSport sport = RunSport.run,
  RunSource source = RunSource.gps,
  List<(int distM, int durSec)> splits = const [],
  List<GeoPoint> route = const [],
  double? distanceM,
  int? movingSec,
}) {
  final splitDist = splits.fold<int>(0, (sum, s) => sum + s.$1);
  final splitDur = splits.fold<int>(0, (sum, s) => sum + s.$2);
  final theStart = start ?? DateTime.utc(2026, 11, 6, 7);
  return RunSession(
    id: id,
    start: theStart,
    end: theStart.add(Duration(seconds: movingSec ?? splitDur)),
    sport: sport,
    type: RunType.free,
    name: '',
    elapsedSec: movingSec ?? splitDur,
    movingSec: movingSec ?? splitDur,
    distanceM: distanceM ?? splitDist.toDouble(),
    source: source,
    route: route,
    splits: [
      for (var i = 0; i < splits.length; i++)
        RunSplit(
          startMs: splits.take(i).fold<int>(0, (sum, s) => sum + s.$2) * 1000,
          distM: splits[i].$1,
          durSec: splits[i].$2,
        ),
    ],
  );
}

List<(int, int)> kilometres(List<int> durations) => [
      for (final dur in durations) (1000, dur),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('best efforts in one run', () {
    test('the fastest five kilometres need not start the run', () {
      final run = makeRun(splits: kilometres([320, 310, 300, 290, 280, 200, 200]));

      final effort = bestEffortInRun(run, BestEffortDistance.fiveKilometres);

      expect(effort, isNotNull);
      expect(effort!.durationSec, closeTo(1270, 0.001));
      expect(effort.startM, closeTo(2000, 0.001));
      expect(effort.runId, 'run-1');
      expect(effort.runStart, DateTime.utc(2026, 11, 6, 7));
    });

    test('a mile slides across kilometre splits', () {
      final run = makeRun(splits: kilometres([300, 200, 300]));

      final effort = bestEffortInRun(run, BestEffortDistance.oneMile);

      expect(effort, isNotNull);
      // 2000 m mark minus 1609.344 m: 500 s - 300 s * 0.390656.
      expect(effort!.durationSec, closeTo(382.8032, 0.001));
      expect(effort.startM, closeTo(390.656, 0.001));
    });

    test('a run shorter than the distance has no effort for it', () {
      final run = makeRun(splits: kilometres([300, 300, 300, 300]));

      expect(bestEffortInRun(run, BestEffortDistance.fiveKilometres), isNull);
      expect(bestEffortInRun(run, BestEffortDistance.oneKilometre)!.durationSec, closeTo(300, 0.001));
      expect(bestEffortInRun(run, BestEffortDistance.oneMile), isNotNull);
    });

    test('the closing part of the run completes a half marathon', () {
      final run = makeRun(
        splits: kilometres(List.filled(21, 300)),
        distanceM: 21500,
        movingSec: 6300 + 200,
      );

      final effort = bestEffortInRun(run, BestEffortDistance.halfMarathon);

      expect(effort, isNotNull);
      expect(effort!.durationSec, closeTo(6300 + 97.5 * 0.4, 0.001));
      expect(effort.startM, closeTo(0, 0.001));
    });

    test('the closing part of the run completes a marathon', () {
      final run = makeRun(
        splits: kilometres(List.filled(42, 300)),
        distanceM: 42500,
        movingSec: 12600 + 200,
      );

      final effort = bestEffortInRun(run, BestEffortDistance.marathon);

      expect(effort, isNotNull);
      expect(effort!.durationSec, closeTo(12600 + 195 * 0.4, 0.001));
    });

    test('a manual run with splits earns efforts without a route', () {
      final run = makeRun(
        source: RunSource.manual,
        splits: kilometres([360, 350, 370]),
      );

      final efforts = bestEffortsInRun(run);

      expect(efforts.map((e) => e.distance), contains(BestEffortDistance.oneKilometre));
      expect(
        efforts.firstWhere((e) => e.distance == BestEffortDistance.oneKilometre).durationSec,
        closeTo(350, 0.001),
      );
    });

    test('a lumped manual log with no splits or route yields nothing', () {
      final run = makeRun(distanceM: 5000, movingSec: 1500);

      expect(bestEffortsInRun(run), isEmpty);
    });

    test('rides earn no running best efforts', () {
      final run = makeRun(sport: RunSport.ride, splits: kilometres(List.filled(6, 120)));

      expect(bestEffortsInRun(run), isEmpty);
    });

    test('zero and negative splits are not interpolated', () {
      final run = makeRun(splits: [
        (1000, 300),
        (0, 999),
        (1000, 0),
        (1000, -5),
        (1000, 300),
      ]);

      final effort = bestEffortInRun(run, BestEffortDistance.oneKilometre);

      expect(effort!.durationSec, closeTo(300, 0.001));
      expect(bestEffortInRun(run, BestEffortDistance.fiveKilometres), isNull);
    });

    test('an impossible pace is not a personal best', () {
      final run = makeRun(splits: kilometres(List.filled(5, 100)));

      expect(bestEffortsInRun(run), isEmpty);
    });

    test('every earned distance is listed shortest first', () {
      final run = makeRun(splits: kilometres(List.filled(11, 300)));

      expect(
        bestEffortsInRun(run).map((e) => e.distance),
        [
          BestEffortDistance.oneKilometre,
          BestEffortDistance.oneMile,
          BestEffortDistance.fiveKilometres,
          BestEffortDistance.tenKilometres,
        ],
      );
    });
  });

  group('best efforts from the route alone', () {
    List<GeoPoint> straightRoute({int points = 60, int stepSec = 30}) {
      const metresPerDegree = 6371000 * 3.141592653589793 / 180;
      return [
        for (var i = 0; i < points; i++)
          GeoPoint(0, i * 100 / metresPerDegree, null, i * stepSec * 1000),
      ];
    }

    test('a gps run without splits is timed from its route', () {
      final run = makeRun(route: straightRoute(), distanceM: 5900, movingSec: 1770);

      final fiveK = bestEffortInRun(run, BestEffortDistance.fiveKilometres);
      final oneK = bestEffortInRun(run, BestEffortDistance.oneKilometre);

      expect(fiveK!.durationSec, closeTo(1500, 0.01));
      expect(oneK!.durationSec, closeTo(300, 0.01));
    });

    test('a route that disagrees with the recorded distance is distrusted', () {
      final run = makeRun(route: straightRoute(), distanceM: 60000, movingSec: 1770);

      expect(bestEffortsInRun(run), isEmpty);
    });

    test('recorded splits win over the route when both exist', () {
      final run = makeRun(
        route: straightRoute(stepSec: 10),
        splits: kilometres(List.filled(5, 360)),
        distanceM: 5900,
        movingSec: 1800,
      );

      final fiveK = bestEffortInRun(run, BestEffortDistance.fiveKilometres);

      expect(fiveK!.durationSec, closeTo(1800, 0.001));
    });
  });

  group('personal bests across runs', () {
    test('the fastest run wins each distance', () {
      final slow = makeRun(id: 'slow', splits: kilometres(List.filled(5, 360)));
      final fast = makeRun(
        id: 'fast',
        start: DateTime.utc(2026, 11, 7, 7),
        splits: kilometres(List.filled(5, 300)),
      );

      final bests = personalBestsInRuns([slow, fast]);

      expect(bests[BestEffortDistance.fiveKilometres]!.runId, 'fast');
      expect(bests[BestEffortDistance.fiveKilometres]!.durationSec, closeTo(1500, 0.001));
      expect(bests[BestEffortDistance.oneKilometre]!.runId, 'fast');
    });

    test('a tie keeps the earlier run', () {
      final early = makeRun(id: 'early', splits: kilometres(List.filled(5, 300)));
      final late = makeRun(
        id: 'late',
        start: DateTime.utc(2026, 11, 7, 7),
        splits: kilometres(List.filled(5, 300)),
      );

      final bests = personalBestsInRuns([late, early]);

      expect(bests[BestEffortDistance.fiveKilometres]!.runId, 'early');
    });

    test('distances nobody earned stay out of the map', () {
      final run = makeRun(splits: kilometres([300, 300]));

      final bests = personalBestsInRuns([run]);

      expect(bests.keys, contains(BestEffortDistance.oneKilometre));
      expect(bests.containsKey(BestEffortDistance.marathon), isFalse);
    });
  });

  group('efforts kept on the run summary', () {
    test('the summary of a run carries its efforts through json', () {
      final run = makeRun(splits: kilometres(List.filled(5, 300)));

      final summary = RunSummary.of(run);
      final restored = RunSummary.fromJson(
        jsonDecode(jsonEncode(summary.toJson())) as Map<String, dynamic>,
      );

      expect(restored.efforts, hasLength(3));
      final fiveK = restored.efforts.firstWhere((e) => e.distance == BestEffortDistance.fiveKilometres);
      expect(fiveK.durationSec, closeTo(1500, 0.001));
      expect(fiveK.runId, 'run-1');
    });

    test('a legacy summary without efforts reads as none earned', () {
      final restored = RunSummary.fromJson({
        'id': 'old',
        'start': DateTime.utc(2026, 1, 1).toIso8601String(),
        'sport': 'run',
        'type': 'free',
        'name': '',
        'distanceM': 5000,
        'movingSec': 1500,
      });

      expect(restored.efforts, isEmpty);
    });

    test('malformed effort entries are skipped, not fatal', () {
      final restored = RunSummary.fromJson({
        'id': 'old',
        'start': DateTime.utc(2026, 1, 1).toIso8601String(),
        'sport': 'run',
        'type': 'free',
        'name': '',
        'distanceM': 5000,
        'movingSec': 1500,
        'efforts': [
          {'d': 'fiveKilometres', 'sec': 1500, 'startM': 0},
          {'d': 'sprint', 'sec': 1, 'startM': 0},
          {'d': 'oneKilometre'},
          'nonsense',
        ],
      });

      expect(restored.efforts, hasLength(1));
      expect(restored.efforts.single.distance, BestEffortDistance.fiveKilometres);
    });

    test('personal bests over summaries keep the fastest, then the earliest', () {
      final slow = RunSummary.of(makeRun(id: 'slow', splits: kilometres(List.filled(5, 360))));
      final fastEarly = RunSummary.of(makeRun(id: 'fast', splits: kilometres(List.filled(5, 300))));
      final fastLate = RunSummary.of(makeRun(
        id: 'fast2',
        start: DateTime.utc(2026, 11, 8, 7),
        splits: kilometres(List.filled(5, 300)),
      ));

      final bests = personalBests([slow, fastLate, fastEarly]);

      expect(bests[BestEffortDistance.fiveKilometres]!.runId, 'fast');
      expect(bests.containsKey(BestEffortDistance.marathon), isFalse);
    });
  });

  group('the run index', () {
    late Directory dir;
    late RunStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('best_efforts');
      store = RunStore.forTesting(dir);
      await store.init();
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('an index from before efforts existed is rebuilt from the run files', () async {
      final run = makeRun(splits: kilometres(List.filled(5, 300)));
      await File('${dir.path}/${run.id}.json').writeAsString(jsonEncode(run.toJson()));
      await File('${dir.path}/index.json').writeAsString(jsonEncode({
        'v': 1,
        'runs': [
          RunSummary(
            id: run.id,
            start: run.start,
            sport: run.sport,
            type: run.type,
            name: '',
            distanceM: 5000,
            movingSec: 1500,
          ).toJson()
        ],
      }));

      final runs = await store.list();

      expect(runs.single.efforts, isNotEmpty);
      final fiveK = runs.single.efforts.firstWhere((e) => e.distance == BestEffortDistance.fiveKilometres);
      expect(fiveK.durationSec, closeTo(1500, 0.001));
    });

    test('a saved run keeps its efforts in the index', () async {
      final run = makeRun(splits: kilometres(List.filled(5, 300)));
      await store.save(run);

      final runs = await store.list();

      expect(runs.single.efforts, isNotEmpty);
    });
  });

  group('screens', () {
    setUp(() => setAppLanguage('en'));

    Widget page(Widget child) => MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child));

    testWidgets('the detail screen lists the run best efforts and marks its personal bests', (tester) async {
      final run = makeRun(splits: kilometres([360, 350, 370]));
      await tester.pumpWidget(page(RunDetailScreen(seed: run)));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.runBestEfforts.toUpperCase()), findsOneWidget);
      expect(find.text('9:29'), findsOneWidget);
      expect(find.text(t.runPb), findsWidgets);
    });

    testWidgets('a ride detail shows no best efforts', (tester) async {
      final run = makeRun(sport: RunSport.ride, splits: kilometres(List.filled(5, 120)));
      await tester.pumpWidget(page(RunDetailScreen(seed: run)));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.runBestEfforts.toUpperCase()), findsNothing);
    });

    testWidgets('the run list leads with personal bests', (tester) async {
      final summary = RunSummary.of(makeRun(splits: kilometres(List.filled(5, 300))));
      await tester.pumpWidget(page(RunListScreen(seed: [summary])));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.runPersonalBests.toUpperCase()), findsOneWidget);
      expect(find.text('25:00'), findsWidgets);
    });
  });
}
