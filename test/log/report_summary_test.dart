import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/screens/sticker_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_colors.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/report_sheet.dart';
import 'package:gymmane/widgets/share_cards.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  RunSummary run({DateTime? start, double meters = 5000, int moving = 1800}) => RunSummary(
        id: 'run-1',
        start: start ?? DateTime(now.year, now.month, now.day, 7),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Riverside',
        distanceM: meters,
        movingSec: moving,
      );

  LoggedSession gym({DateTime? start}) => LoggedSession(
        start ?? DateTime(now.year, now.month, now.day, 18),
        1800,
        [
          LoggedExercise('bench', 'Bench Press', 'chest', [LoggedSet(8, 60), LoggedSet(8, 60)]),
        ],
      );

  LoggedSession treadmill({DateTime? start}) => LoggedSession(
        start ?? DateTime(now.year, now.month, now.day, 18),
        1800,
        [
          LoggedExercise('treadmill', 'Treadmill', 'quads', [LoggedSet(0, 0, sec: 1800, km: 4)]),
        ],
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
    setAppLanguage('en');
  });

  void withRuns(List<RunSummary> runs, {bool Function(String id)? isCardio}) {
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: isCardio ?? fit.isCardio,
      runs: runs,
    );
  }

  Future<void> pumpSheet(WidgetTester tester, void Function(BuildContext) open) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(onPressed: () => open(context), child: const Text('open')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  group('the report reads both kinds', () {
    test('a run-only range counts an activity and its time, and no strength', () {
      withRuns([run()]);
      final r = fit.rangeReport(today, today);

      expect(r.activities, 1);
      expect(r.minutes, 30);
      expect(r.distanceM, 5000);
      expect(r.activeDays, 1);
      expect(r.hasStrength, isFalse);
      expect(r.sets, 0);
      expect(r.volume, 0);
      expect(r.empty, isFalse, reason: 'a run is not an empty report');
    });

    test('a strength-only range has no distance and keeps its tonnage', () {
      fit.sessions.add(gym());
      withRuns(const []);
      final r = fit.rangeReport(today, today);

      expect(r.activities, 1);
      expect(r.hasStrength, isTrue);
      expect(r.sets, 2);
      expect(r.volume, 960);
      expect(r.distanceM, isNull);
    });

    test('a mixed range keeps distance and tonnage apart', () {
      fit.sessions.add(gym());
      withRuns([run()]);
      final r = fit.rangeReport(today, today);

      expect(r.activities, 2);
      expect(r.distanceM, 5000);
      expect(r.volume, 960);
      expect(r.minutes, 60);
    });

    test('an all-cardio session adds distance but no sets or tonnage', () {
      fit.sessions.add(treadmill());
      withRuns(const [], isCardio: (id) => id == 'treadmill');
      final r = fit.rangeReport(today, today);

      expect(r.activities, 1);
      expect(r.distanceM, 4000);
      expect(r.hasStrength, isFalse);
      expect(r.sets, 0);
      expect(r.volume, 0);
    });

    test('the previous period compares activities with activities', () {
      fit.sessions.add(gym(start: today.subtract(const Duration(days: 10)).add(const Duration(hours: 18))));
      withRuns([run(start: today.subtract(const Duration(days: 10)).add(const Duration(hours: 7)))]);
      fit.sessions.add(gym());
      final r = fit.rangeReport(today.subtract(const Duration(days: 6)), today);

      expect(r.prev, isNotNull);
      expect(r.prev!.activities, 2);
      expect(r.prev!.sets, 2);
      expect(r.prev!.volume, 960);
    });

    testWidgets('the sheet dashes absent strength and names the distance', (tester) async {
      withRuns([run()]);
      await pumpSheet(tester, showReportSheet);

      expect(find.text('—'), findsNWidgets(2), reason: 'sets and volume are absent');
      expect(find.text('${t.runDistance} · ${fit.distanceLabel(5)}'), findsOneWidget);
      expect(find.text(t.reportShareCsv), findsNothing, reason: 'no strength to export');
    });
  });

  group('the share card asks the fold for its window', () {
    Widget card(ShareKind kind) => MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => Scaffold(body: Center(child: ShareCard(kind: kind, gc: context.gc))),
          ),
        );

    testWidgets('a cardio-only streak card dashes the volume slot', (tester) async {
      withRuns([run()]);
      await tester.pumpWidget(card(ShareKind.streak));

      expect(find.text(t.shareSessionsLabel), findsOneWidget);
      expect(find.text('1'), findsNWidgets(2), reason: 'the streak and the sessions count');
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('a strength week still shows its volume', (tester) async {
      fit.sessions.add(gym());
      withRuns(const []);
      await tester.pumpWidget(card(ShareKind.body));

      expect(find.text('2'), findsOneWidget, reason: 'weekly sets');
      expect(find.text('—'), findsNothing);
    });
  });

  group('the sticker follows the session kind', () {
    testWidgets('a cardio session stickers time, distance and pace', (tester) async {
      withRuns(const [], isCardio: (id) => id == 'treadmill');
      await pumpSheet(tester, (context) => showStickerEditor(context, treadmill()));

      expect(find.text(t.timeCaps), findsOneWidget);
      expect(find.text(t.runDistance.toUpperCase()), findsOneWidget);
      expect(find.text(t.runPace.toUpperCase()), findsOneWidget);
      expect(find.text(t.volume), findsNothing);
      expect(find.text(t.setsCaps), findsNothing);
    });

    testWidgets('a run lights the week dots', (tester) async {
      final weekStart = fit.weekStartDate;
      final liftDay = weekStart.isAtSameMomentAs(today) ? weekStart.add(const Duration(days: 1)) : weekStart;
      fit.sessions.add(gym(start: liftDay.add(const Duration(hours: 18))));
      withRuns([run()]);
      await pumpSheet(tester, (context) => showStickerEditor(context, gym()));
      await tester.tap(find.text(t.stickerStreak));
      await tester.pump(const Duration(milliseconds: 340));
      await tester.tap(find.byIcon(PhosphorIconsRegular.equals));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('2/7'), findsOneWidget);
    });

    testWidgets('a strength session keeps time, volume and sets', (tester) async {
      withRuns(const []);
      await pumpSheet(tester, (context) => showStickerEditor(context, gym()));

      expect(find.text(t.timeCaps), findsOneWidget);
      expect(find.text(t.volume), findsOneWidget);
      expect(find.text(t.setsCaps), findsOneWidget);
      expect(find.text(t.runPace.toUpperCase()), findsNothing);
    });

    testWidgets('a run stickers time, distance and pace', (tester) async {
      final r = RunSession(
        id: 'run-sticker',
        start: today.add(const Duration(hours: 7)),
        end: today.add(const Duration(hours: 7, minutes: 30)),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Riverside',
        elapsedSec: 1800,
        movingSec: 1750,
        distanceM: 5000,
        source: RunSource.gps,
      );
      await pumpSheet(tester, (context) => showRunStickerEditor(context, r));

      expect(find.text(t.runMoving.toUpperCase()), findsOneWidget);
      expect(find.text(t.runDistance.toUpperCase()), findsOneWidget);
      expect(find.text(t.runPace.toUpperCase()), findsOneWidget);
    });
  });
}
