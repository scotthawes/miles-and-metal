import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/week_summary.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

void main() {
  RunSummary at(DateTime start, double meters) => RunSummary(
        id: 'run-${start.millisecondsSinceEpoch}',
        start: start,
        sport: RunSport.run,
        type: RunType.free,
        name: '',
        distanceM: meters,
        movingSec: 600,
      );

  test('the week starts on Monday and counts only runs inside it', () {
    final now = DateTime(2026, 11, 6, 18); // Friday
    final runs = [
      at(DateTime(2026, 11, 6, 7), 5000),
      at(DateTime(2026, 11, 2, 7), 3000), // Monday
      at(DateTime(2026, 11, 1, 7), 9000), // Sunday before
      at(DateTime(2026, 10, 30, 7), 4000),
    ];

    final week = runsThisWeek(runs, now);

    expect(week.count, 2);
    expect(week.km, 8);
  });

  test('a run late on Sunday still belongs to the week that just ended', () {
    final now = DateTime(2026, 11, 8, 23, 50); // Sunday
    final runs = [at(DateTime(2026, 11, 8, 23, 50), 1200)];

    expect(runsThisWeek(runs, now).count, 1);
    expect(runsThisWeek(runs, now).km, 1.2);
  });

  test('a day lists only the runs that started on it', () {
    final runs = [
      at(DateTime(2026, 11, 6, 7), 5000),
      at(DateTime(2026, 11, 6, 23, 50), 3000),
      at(DateTime(2026, 11, 7, 7), 9000),
    ];

    final day = runsOnDay(runs, DateTime(2026, 11, 6));

    expect(day.length, 2);
    expect(day.last.start.toLocal().hour, 23);
  });

  test('an empty week is zero rather than a crash', () {
    expect(runsThisWeek(const [], DateTime(2026, 11, 6)).count, 0);
    expect(runsThisWeek(const [], DateTime(2026, 11, 6)).km, 0);
  });
}
