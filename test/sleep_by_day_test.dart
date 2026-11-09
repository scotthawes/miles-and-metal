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

  test('a day with only a nap keeps the nap', () {
    final rows = [row(at(9, 15, 0), 20)];
    final days = HealthMetrics.byDay(HealthMetric.sleep, rows);

    expect(days.values.single.first, 20);
  });
}
