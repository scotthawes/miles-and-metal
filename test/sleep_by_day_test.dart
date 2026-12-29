import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/health_metrics.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
  });

  DateTime at(int day, int hour, int minute) => DateTime(2026, 11, day, hour, minute);
  List<double> row(DateTime end, int minutes) => [end.millisecondsSinceEpoch.toDouble(), minutes.toDouble()];

  test('the longest sleep ending that morning is the night', () {
    final rows = [
      row(at(9, 6, 30), 450),
      row(at(9, 14, 0), 45),
    ];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);
    final values = days[HealthMetrics.dayKey(at(9, 12, 0))]!;

    expect(values.first, 450);
    expect(values[1], at(9, 6, 30).millisecondsSinceEpoch.toDouble());
  });

  test('sleep belongs to the wake-up day, not the bedtime day', () {
    final rows = [row(at(9, 6, 45), 480)];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.keys.single, HealthMetrics.dayKey(at(9, 12, 0)));
  });

  test('a revoked permission drops the stored series', () {
    fit.healthByDay[HealthMetric.sleep] = {'2026-11-09': [450, 0]};
    fit.healthByDay[HealthMetric.restingHr] = {'2026-11-09': [52]};

    expect(fit.pruneUngranted({HealthMetric.sleep}), isTrue);
    expect(fit.healthByDay.keys, [HealthMetric.sleep]);
  });

  // Attribution edge cases around midnight and the clock changes. The rows
  // are built from local DateTimes, so the day keys hold in any timezone the
  // test runs in; under TZ=Europe/London the March/October cases below also
  // span the real DST transitions (spring forward 2026-03-29, back 2026-10-25).

  test('sleep ending just after midnight belongs to the day it ends on', () {
    final rows = [row(at(10, 0, 30), 420)];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.keys.single, HealthMetrics.dayKey(at(10, 12, 0)));
    expect(days.values.single.first, 420);
  });

  test('sleep ending before midnight stays on the day it ends on', () {
    final rows = [row(at(10, 23, 50), 400)];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.keys.single, HealthMetrics.dayKey(at(10, 12, 0)));
  });

  test('a night split by the spring clock change counts once, on wake day', () {
    // Segment before the jump ends at 00:30 on the change Sunday; the main
    // segment ends that morning. Both end on 2026-03-29 local, so the night
    // is one entry under that day — no phantom entry on the day before, and
    // the segments are not summed into a double-counted night.
    final rows = [
      row(DateTime(2026, 3, 29, 0, 30), 150),
      row(DateTime(2026, 3, 29, 7, 0), 330),
    ];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.keys.single, '2026-03-29');
    expect(days.values.single, [330, DateTime(2026, 3, 29, 7, 0).millisecondsSinceEpoch.toDouble()]);
  });

  test('a night split by the autumn clock change counts once, on wake day', () {
    // 01:30 is the ambiguous hour on the fallback Sunday; whichever side of
    // the repeated hour a segment ends on, it ends locally on 2026-10-25.
    final rows = [
      row(DateTime(2026, 10, 25, 1, 30), 120),
      row(DateTime(2026, 10, 25, 7, 30), 360),
    ];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.keys.single, '2026-10-25');
    expect(days.values.single.first, 360);
  });

  test('the trailing series leaves missing nights empty, not zero', () {
    // This is what the Progress 7/30-day averages divide by: recorded nights
    // only. A missing night must stay null so it cannot drag the average
    // down as a zero.
    String keyDaysAgo(int days) {
      final now = DateTime.now();
      return HealthMetrics.dayKey(DateTime(now.year, now.month, now.day - days));
    }

    fit.healthByDay[HealthMetric.sleep] = {
      keyDaysAgo(0): [480, 0],
      keyDaysAgo(6): [420, 0],
      keyDaysAgo(29): [300, 0],
    };

    final week = fit.healthSeries(HealthMetric.sleep, 7);
    expect(week, hasLength(7));
    expect(week.whereType<double>(), [420, 480]); // oldest first, recorded only
    expect(week.where((v) => v == null), hasLength(5));

    final month = fit.healthSeries(HealthMetric.sleep, 30);
    expect(month.whereType<double>(), [300, 420, 480]);
    expect(month.where((v) => v == null), hasLength(27));
  });

  test('a day with only a nap keeps the nap', () {
    final rows = [row(at(9, 15, 0), 20)];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.values.single.first, 20);
  });
}
