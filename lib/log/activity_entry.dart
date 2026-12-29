import '../models/workout.dart';
import '../runs/store/run_store.dart';

enum ActivityKind { strength, cardio }

sealed class ActivityEntry {
  const ActivityEntry();

  DateTime get start;

  ActivityKind get kind;

  int get durationSec;

  Object get payload;

  String get id => '${kind.name}:${start.millisecondsSinceEpoch}';

  DateTime get day => DateTime(start.year, start.month, start.day);
}

final class StrengthEntry extends ActivityEntry {
  const StrengthEntry(this.session, {this.kind = ActivityKind.strength});

  final LoggedSession session;

  @override
  final ActivityKind kind;

  @override
  Object get payload => session;

  @override
  DateTime get start => session.day;

  @override
  int get durationSec => session.durationSec;
}

final class CardioEntry extends ActivityEntry {
  const CardioEntry(this.run);

  final RunSummary run;

  @override
  Object get payload => run;

  @override
  DateTime get start => run.start.toLocal();

  @override
  ActivityKind get kind => ActivityKind.cardio;

  @override
  int get durationSec => run.movingSec;
}
