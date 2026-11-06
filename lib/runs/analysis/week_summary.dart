import '../store/run_store.dart';

/// Runs since Monday of the week [now] falls in, and how far they went.
class RunWeekSummary {
  const RunWeekSummary(this.count, this.distanceM);

  final int count;
  final double distanceM;

  double get km => distanceM / 1000;
}

List<RunSummary> runsOnDay(List<RunSummary> runs, DateTime day) => [
      for (final run in runs)
        if (run.start.toLocal().year == day.year &&
            run.start.toLocal().month == day.month &&
            run.start.toLocal().day == day.day)
          run,
    ];

RunWeekSummary runsThisWeek(List<RunSummary> runs, DateTime now) {
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));
  final week = runs.where((r) => !r.start.toLocal().isBefore(monday));
  return RunWeekSummary(
    week.length,
    week.fold<double>(0, (sum, r) => sum + r.distanceM),
  );
}
