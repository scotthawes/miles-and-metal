import '../model/run_session.dart';
import 'hr_tracker.dart';

typedef HrWindowReader = Future<List<List<double>>?> Function(DateTime from, DateTime to);

class HealthHrFallback {
  const HealthHrFallback({required this.read});

  final HrWindowReader read;

  Future<RunSession> apply(RunSession run) async {
    if (run.hr.isNotEmpty) return run;
    final rows = await read(run.start, run.end);
    if (rows == null || rows.isEmpty) return run;
    final samples = <HrSample>[
      for (final row in rows)
        if (row.length >= 2) HrSample(row[0].round(), row[1].round()),
    ];
    final summary = HrTracker.summarise(samples);
    if (summary.avg == null) return run;
    return run.withHr(avgHr: summary.avg, maxHr: summary.max, hr: samples);
  }
}
