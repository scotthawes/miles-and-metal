import 'package:flutter/foundation.dart';

import '../models/workout.dart';
import '../runs/store/run_store.dart';
import 'activity_entry.dart';

class MonthTotals {
  const MonthTotals({
    required this.workouts,
    required this.seconds,
    required this.sets,
    required this.volume,
  });

  final int workouts;
  final int seconds;
  final int sets;
  final double volume;
}

List<LoggedSession> _noSessions() => const [];

bool _nothingIsCardio(String id) => false;

/// The app's one training log: gym sessions and cardio behind one interface.
///
/// Read-only. Writes stay with [FitState] (sessions) and [RunStore] (runs);
/// this module unions them, owns the day key, and classifies each entry.
/// Runs count as workouts, duration and distance, never as sets or tonnage.
class TrainingLog extends ChangeNotifier {
  TrainingLog({
    List<LoggedSession> Function()? sessions,
    bool Function(String id)? isCardio,
    RunStore? store,
  })  : _sessions = sessions ?? _noSessions,
        _isCardio = isCardio ?? _nothingIsCardio,
        _store = store;

  static TrainingLog instance = TrainingLog();

  final List<LoggedSession> Function() _sessions;
  final bool Function(String id) _isCardio;
  final RunStore? _store;

  List<RunSummary> _runs = const [];
  bool _degraded = false;

  bool get degraded => _degraded;

  List<RunSummary> get runs => _runs;

  Future<void> hydrate() async {
    final store = _store;
    if (store == null) return;
    try {
      _runs = await store.list();
      _degraded = false;
    } catch (error) {
      _degraded = true;
      debugPrint('TrainingLog: run index unavailable: $error');
    }
    notifyListeners();
  }

  void replaceRuns(List<RunSummary> runs) {
    _runs = List.unmodifiable(runs);
    notifyListeners();
  }

  /// Listeners of the gym store call this so the log rebuilds when a session
  /// is added, edited or deleted.
  void sessionsChanged() => notifyListeners();

  ActivityKind kindOfSession(LoggedSession session) =>
      session.exercises.isNotEmpty && session.exercises.every((e) => _isCardio(e.id))
          ? ActivityKind.cardio
          : ActivityKind.strength;

  List<ActivityEntry> entriesOn(DateTime day) {
    final key = DateTime(day.year, day.month, day.day);
    final entries = <ActivityEntry>[
      for (final session in _sessions())
        if (_sameDay(session.day, key)) StrengthEntry(session),
      for (final run in _runs)
        if (_sameDay(run.start.toLocal(), key)) CardioEntry(run),
    ]..sort(_oldestFirst);
    return entries;
  }

  List<ActivityEntry> entriesInMonth(DateTime month) {
    final entries = <ActivityEntry>[
      for (final session in _sessions())
        if (_inMonth(session.day, month)) StrengthEntry(session),
      for (final run in _runs)
        if (_inMonth(run.start.toLocal(), month)) CardioEntry(run),
    ]..sort(_newestFirst);
    return entries;
  }

  Set<DateTime> trainedDaysInMonth(DateTime month) => {
        for (final entry in entriesInMonth(month)) entry.day,
      };

  MonthTotals monthTotals(DateTime month) {
    var workouts = 0;
    var seconds = 0;
    var sets = 0;
    var volume = 0.0;
    for (final entry in entriesInMonth(month)) {
      workouts++;
      seconds += entry.durationSec;
      if (entry is StrengthEntry) {
        sets += entry.session.setCount;
        volume += entry.session.volume;
      }
    }
    return MonthTotals(workouts: workouts, seconds: seconds, sets: sets, volume: volume);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _inMonth(DateTime date, DateTime month) =>
      date.year == month.year && date.month == month.month;

  static int _oldestFirst(ActivityEntry a, ActivityEntry b) => a.start.compareTo(b.start);

  static int _newestFirst(ActivityEntry a, ActivityEntry b) => b.start.compareTo(a.start);
}
