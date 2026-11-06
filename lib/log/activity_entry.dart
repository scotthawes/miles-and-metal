import '../models/workout.dart';
import '../runs/store/run_store.dart';

enum ActivityKind { strength, cardio }

/// One thing the user did, as the training log sees it.
///
/// Sealed: a caller switches once instead of asking which store answered. It
/// deliberately exposes nothing about where the entry is stored.
sealed class ActivityEntry {
  const ActivityEntry();

  DateTime get start;

  ActivityKind get kind;

  int get durationSec;

  DateTime get day => DateTime(start.year, start.month, start.day);
}

final class StrengthEntry extends ActivityEntry {
  const StrengthEntry(this.session);

  final LoggedSession session;

  @override
  DateTime get start => session.day;

  @override
  ActivityKind get kind => ActivityKind.strength;

  @override
  int get durationSec => session.durationSec;
}

final class CardioEntry extends ActivityEntry {
  const CardioEntry(this.run);

  final RunSummary run;

  @override
  DateTime get start => run.start.toLocal();

  @override
  ActivityKind get kind => ActivityKind.cardio;

  @override
  int get durationSec => run.movingSec;
}
