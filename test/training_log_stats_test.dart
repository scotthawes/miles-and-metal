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

  RunSummary runToday() => RunSummary(
        id: 'run-today',
        start: DateTime(now.year, now.month, now.day, 7),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Morning run',
        distanceM: 5000,
        movingSec: 1800,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    TrainingLog.instance.replaceRuns(const []);
  });

  tearDown(() => TrainingLog.instance.replaceRuns(const []));

  test('a run counts as a session, a streak day and a done day', () {
    expect(fit.hasData, isFalse);

    TrainingLog.instance.replaceRuns([runToday()]);

    expect(fit.hasData, isTrue);
    expect(fit.totalSessions, 1);
    expect(fit.currentStreak, 1);
    expect(fit.sessionsThisWeek, 1);
    final todayIndex = (now.weekday - fit.weekStartDay + 7) % 7;
    expect(fit.isDayDone(todayIndex), isTrue);
  });

  test('a run adds time but never sets or tonnage', () {
    TrainingLog.instance.replaceRuns([runToday()]);

    expect(fit.totalTime.inSeconds, 1800);
    expect(fit.totalSets, 0);
    expect(fit.totalVolumeKg, 0);
  });

  test('a run-only day is active on the heatmap without load', () {
    TrainingLog.instance.replaceRuns([runToday()]);

    final levels = fit.heatmapLevels;

    expect(levels.last, 1);
  });

  test('a run counts in the year grid', () {
    TrainingLog.instance.replaceRuns([runToday()]);

    expect(fit.sessionsByMonth[now.month - 1], 1);
  });

  test('gym numbers are untouched by a run', () {
    TrainingLog.instance.replaceRuns([runToday()]);

    expect(fit.sessions, isEmpty);
    expect(fit.volumeThisWeekKg, 0);
    expect(fit.weekSetCount, 0);
  });
}
