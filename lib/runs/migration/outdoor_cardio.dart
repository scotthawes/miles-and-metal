import '../../models/workout.dart';
import '../model/run_session.dart';

class OutdoorCardioMigration {
  const OutdoorCardioMigration(this.runs, this.sessions);

  final List<RunSession> runs;
  final List<LoggedSession> sessions;
}

const _outdoorCardio = {'outdoor-run': RunSport.run, 'outdoor-cycling': RunSport.ride};

OutdoorCardioMigration migrateOutdoorCardio(List<LoggedSession> sessions) {
  final runs = <RunSession>[];
  final kept = <LoggedSession>[];

  for (final session in sessions) {
    final remaining = <LoggedExercise>[];
    for (var i = 0; i < session.exercises.length; i++) {
      final exercise = session.exercises[i];
      final sport = _outdoorCardio[exercise.id];
      if (sport == null) {
        remaining.add(exercise);
        continue;
      }
      final distanceKm = exercise.sets.fold<double>(0, (sum, set) => sum + (set.km ?? 0));
      final setSeconds = exercise.sets.fold<int>(0, (sum, set) => sum + (set.sec ?? 0));
      final seconds = setSeconds > 0 ? setSeconds : session.durationSec;
      runs.add(RunSession(
        id: 'migrated-${session.date.toUtc().millisecondsSinceEpoch}-$i-${exercise.id}',
        start: session.date.subtract(Duration(seconds: seconds)),
        end: session.date,
        sport: sport,
        type: RunType.free,
        name: exercise.name,
        elapsedSec: seconds,
        movingSec: seconds,
        distanceM: distanceKm * 1000,
        source: RunSource.manual,
        avgHr: session.hrAvg,
        maxHr: session.hrMax,
        migratedFrom: session.date.toUtc().toIso8601String(),
      ));
    }

    if (remaining.length == session.exercises.length) {
      kept.add(session);
    } else if (remaining.isNotEmpty) {
      kept.add(LoggedSession(
        session.date,
        session.durationSec,
        remaining,
        routineId: session.routineId,
        name: session.name,
        hrAvg: session.hrAvg,
        hrMax: session.hrMax,
        sleep: session.sleep,
        energy: session.energy,
        deload: session.deload,
      ));
    }
  }

  return OutdoorCardioMigration(runs, kept);
}
