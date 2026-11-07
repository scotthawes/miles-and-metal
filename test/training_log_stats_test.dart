import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();

  RunSummary runAt(DateTime start) => RunSummary(
        id: 'run-${start.millisecondsSinceEpoch}',
        start: start,
        sport: RunSport.run,
        type: RunType.free,
        name: 'Morning run',
        distanceM: 5000,
        movingSec: 1800,
      );

  RunSummary runToday() => runAt(DateTime(now.year, now.month, now.day, 7));

  void useRuns(List<RunSummary> runs) {
    TrainingLog.instance = TrainingLog(
      sessions: () => fit.sessions,
      isCardio: fit.isCardio,
      runs: runs,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    useRuns(const []);
  });

  tearDown(() => useRuns(const []));

  test('a run counts as a session, a streak day and a done day', () {
    expect(fit.hasData, isFalse);

    useRuns([runToday()]);

    expect(fit.hasData, isTrue);
    expect(fit.totalSessions, 1);
    expect(fit.currentStreak, 1);
    expect(fit.sessionsThisWeek, 1);
    final todayIndex = (now.weekday - fit.weekStartDay + 7) % 7;
    expect(fit.isDayDone(todayIndex), isTrue);
  });

  test('a run adds time but never sets or tonnage', () {
    useRuns([runToday()]);

    expect(fit.totalTime.inSeconds, 1800);
    expect(fit.totalSets, 0);
    expect(fit.totalVolumeKg, 0);
  });

  test('a run-only day is active on the heatmap without load', () {
    useRuns([runToday()]);

    final levels = fit.heatmapLevels;

    expect(levels.last, 1);
  });

  test('a run counts in the year grid', () {
    useRuns([runToday()]);

    expect(fit.sessionsByMonth[now.month - 1], 1);
  });

  test('gym numbers are untouched by a run', () {
    useRuns([runToday()]);

    expect(fit.sessions, isEmpty);
    expect(fit.volumeThisWeekKg, 0);
    expect(fit.weekSetCount, 0);
  });

  test('a run at the start of this week counts', () {
    useRuns([runAt(fit.weekStartDate)]);

    expect(fit.sessionsThisWeek, 1);
  });

  test('a run next week is not counted this week', () {
    useRuns([runAt(fit.weekStartDate.add(const Duration(days: 7, hours: 7)))]);

    expect(fit.sessionsThisWeek, 0);
  });

  test('a run distance is available to the profile', () {
    useRuns([runToday()]);

    expect(fit.totalDistanceM, 5000);
    expect(fit.distanceThisYearM, 5000);
  });

  test('no runs means no distance rather than zero', () {
    useRuns(const []);

    expect(fit.totalDistanceM, isNull);
    expect(fit.distanceThisYearM, isNull);
  });
}
