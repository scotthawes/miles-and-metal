import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/analysis/race_prediction.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/runs/ui/race_pace_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final day = DateTime.utc(2026, 11, 6, 7);

  RunSummary run({
    required String id,
    double distanceM = 10000,
    int movingSec = 3000,
    DateTime? start,
    RunSport sport = RunSport.run,
  }) => RunSummary(
    id: id,
    start: start ?? day,
    sport: sport,
    type: RunType.free,
    name: id,
    distanceM: distanceM,
    movingSec: movingSec,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    TrainingLog.instance = TrainingLog(sessions: () => fit.sessions, isCardio: fit.isCardio, runs: const []);
    setAppLanguage('en');
  });

  group('goal pace calculator', () {
    test('per-kilometre and per-mile pace come from distance and target time', () {
      final tenK = goalPaceFor(distanceM: 10000, targetTimeSec: 3000);
      expect(tenK!.secPerKm, 300);
      expect(tenK.secPerMile, 483);

      final marathon = goalPaceFor(distanceM: 42195, targetTimeSec: 12600);
      expect(marathon!.secPerKm, 299);
      expect(marathon.secPerMile, 481);
    });

    test('nonsense inputs have no goal pace', () {
      expect(goalPaceFor(distanceM: 0, targetTimeSec: 3000), isNull);
      expect(goalPaceFor(distanceM: -5000, targetTimeSec: 3000), isNull);
      expect(goalPaceFor(distanceM: 10000, targetTimeSec: 0), isNull);
      expect(goalPaceFor(distanceM: 10000, targetTimeSec: -10), isNull);
    });

    test('a typed target time parses hours, minutes, seconds or plain seconds', () {
      expect(parseGoalTimeSec('1:45:00'), 6300);
      expect(parseGoalTimeSec('45:00'), 2700);
      expect(parseGoalTimeSec('90:00'), 5400);
      expect(parseGoalTimeSec('2700'), 2700);
      expect(parseGoalTimeSec(' 5:30 '), 330);
      expect(parseGoalTimeSec('0:00'), 0);
    });

    test('a malformed target time does not parse', () {
      for (final raw in ['', '   ', 'abc', '1:60:00', '1:00:60', '1:2:3:4', '-5:00', '5:', ':30', '1.5:00']) {
        expect(parseGoalTimeSec(raw), isNull, reason: raw);
      }
    });
  });

  group('Riegel prediction', () {
    test('the same distance predicts the same time with a narrow band', () {
      final predicted = predictRace([run(id: 'a')], RaceDistance.tenK);
      expect(predicted, isNotNull);
      expect(predicted!.predictedSec, 3000);
      expect(predicted.lowSec, 2940);
      expect(predicted.highSec, 3060);
      expect(predicted.basisDistanceM, 10000);
      expect(predicted.basisTimeSec, 3000);
    });

    test('other distances follow Riegel from a 50 minute 10k', () {
      final runs = [run(id: 'a')];
      expect(predictRace(runs, RaceDistance.fiveK)!.predictedSec, closeTo(1439, 2));
      expect(predictRace(runs, RaceDistance.halfMarathon)!.predictedSec, closeTo(6619, 2));
      expect(predictRace(runs, RaceDistance.marathon)!.predictedSec, closeTo(13801, 2));
      expect(riegelTimeSec(fromDistanceM: 0, fromTimeSec: 3000, toDistanceM: 5000), isNull);
      expect(riegelTimeSec(fromDistanceM: 5000, fromTimeSec: 0, toDistanceM: 10000), isNull);
    });

    test('the band widens the further the target sits from the basis run', () {
      final runs = [run(id: 'a')];
      final same = predictRace(runs, RaceDistance.tenK)!;
      final farther = predictRace(runs, RaceDistance.marathon)!;
      expect(farther.lowSec, lessThan(farther.predictedSec));
      expect(farther.predictedSec, lessThan(farther.highSec));
      final sameShare = (same.highSec - same.lowSec) / same.predictedSec;
      final fartherShare = (farther.highSec - farther.lowSec) / farther.predictedSec;
      expect(fartherShare, greaterThan(sameShare));
    });

    test('the basis run is the recent run closest in distance to the target', () {
      final runs = [
        run(id: 'tempo', start: day),
        run(id: 'long', distanceM: 21000, movingSec: 6400, start: day.subtract(const Duration(days: 7))),
      ];
      expect(predictRace(runs, RaceDistance.marathon)!.basisDistanceM, 21000);
      expect(predictRace(runs, RaceDistance.fiveK)!.basisDistanceM, 10000);
    });

    test('equally distant basis runs resolve to the faster pace', () {
      final runs = [
        run(id: 'slow-half', distanceM: 5000, movingSec: 1800),
        run(id: 'fast-double', distanceM: 20000, movingSec: 5400),
      ];
      final predicted = predictRace(runs, RaceDistance.tenK)!;
      expect(predicted.basisDistanceM, 20000);
      expect(predicted.basisTimeSec, 5400);
    });

    test('all standard distances are predicted in ascending order', () {
      final predictions = predictRaces([run(id: 'a')]);
      expect(predictions.map((p) => p.distance), [
        RaceDistance.fiveK,
        RaceDistance.tenK,
        RaceDistance.halfMarathon,
        RaceDistance.marathon,
      ]);
      for (var i = 1; i < predictions.length; i++) {
        expect(predictions[i].predictedSec, greaterThan(predictions[i - 1].predictedSec));
      }
    });

    test('rides, short efforts and implausible paces are not a basis', () {
      expect(predictRaces([]), isEmpty);
      expect(predictRaces([run(id: 'ride', sport: RunSport.ride)]), isEmpty);
      expect(predictRaces([run(id: 'short', distanceM: 800, movingSec: 240)]), isEmpty);
      expect(predictRaces([run(id: 'too-fast', distanceM: 5000, movingSec: 500)]), isEmpty);
      expect(predictRaces([run(id: 'too-slow', distanceM: 5000, movingSec: 10000)]), isEmpty);
      expect(predictRaces([run(id: 'no-time', movingSec: 0)]), isEmpty);
    });

    test('runs older than the recent window stop being a basis', () {
      final fresh = run(id: 'fresh', start: day);
      final stale = run(
        id: 'stale',
        distanceM: 21000,
        movingSec: 6400,
        start: day.subtract(const Duration(days: 91)),
      );
      final predicted = predictRace([fresh, stale], RaceDistance.marathon)!;
      expect(predicted.basisDistanceM, 10000);

      final inside = run(
        id: 'inside',
        distanceM: 21000,
        movingSec: 6400,
        start: day.subtract(const Duration(days: 89)),
      );
      expect(predictRace([fresh, inside], RaceDistance.marathon)!.basisDistanceM, 21000);
    });

    test('an explicit reference time drops runs outside its window', () {
      final runs = [run(id: 'a')];
      expect(predictRaces(runs, reference: day.add(const Duration(days: 91))), isEmpty);
      expect(predictRaces(runs, reference: day), isNotEmpty);
      expect(predictRaces(runs, reference: day.subtract(const Duration(days: 1))), isEmpty);
    });
  });

  group('race pace screen', () {
    Widget page(Widget child) => MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: child),
    );

    testWidgets('predictions from recent runs appear with their basis and range', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(page(RacePaceScreen(seed: [run(id: 'a')])));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.racePacePredictor.toUpperCase()), findsOneWidget);
      expect(find.text(t.programmeDistance10k), findsWidgets);
      expect(find.text('50:00'), findsWidgets);
      expect(find.textContaining('49:00'), findsWidgets);
      expect(find.textContaining('51:00'), findsWidgets);
      expect(find.textContaining(t.racePaceBasis('10.00 ${t.runKm}', '50:00')), findsWidgets);
    });

    testWidgets('a typed goal time turns into per-kilometre and per-mile pace', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(page(RacePaceScreen(seed: [run(id: 'a')])));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(find.byType(TextField), '50:00');
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.programmeRacePace('5:00')), findsOneWidget);
      expect(find.text(t.racePacePerMile('8:03')), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'soon');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(t.racePaceTimeInvalid), findsOneWidget);
      expect(find.text(t.programmeRacePace('5:00')), findsNothing);
    });

    testWidgets('with no usable runs the predictor says so but the calculator still works', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(page(const RacePaceScreen(seed: [])));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(t.racePaceNoRuns), findsOneWidget);

      await tester.enterText(find.byType(TextField), '50:00');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(t.programmeRacePace('5:00')), findsOneWidget);
    });
  });
}
