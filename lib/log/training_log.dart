import 'package:flutter/foundation.dart';

import '../models/workout.dart';
import '../runs/model/run_session.dart';
import '../runs/store/run_store.dart';
import 'activity_entry.dart';
import 'metrics.dart';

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

class StrengthTotals {
  const StrengthTotals({required this.sessions, required this.sets, required this.volume});

  final int sessions;
  final int sets;
  final double volume;

  bool get present => sessions > 0;
}

List<LoggedSession> _noSessions() => const [];

bool _nothingIsCardio(String id) => false;

class TrainingLog extends ChangeNotifier {
  TrainingLog({
    List<LoggedSession> Function()? sessions,
    bool Function(String id)? isCardio,
    RunStore? store,
    List<RunSummary> runs = const [],
    void Function(LoggedSession session)? saveSession,
    void Function(LoggedSession session)? deleteSession,
  })  : _sessions = sessions ?? _noSessions,
        _isCardio = isCardio ?? _nothingIsCardio,
        _store = store,
        _runs = List.unmodifiable(runs),
        _saveSession = saveSession,
        _deleteSession = deleteSession;

  static TrainingLog instance = TrainingLog();

  final List<LoggedSession> Function() _sessions;
  final bool Function(String id) _isCardio;
  final RunStore? _store;
  final void Function(LoggedSession session)? _saveSession;
  final void Function(LoggedSession session)? _deleteSession;

  List<RunSummary> _runs;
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
      _runs = const [];
      _degraded = true;
      debugPrint('TrainingLog: run index unavailable: $error');
    }
    notifyListeners();
  }

  Future<bool> saveRun(RunSession run) async {
    final store = _store;
    if (store == null) return false;
    final startMs = run.start.millisecondsSinceEpoch;
    for (final existing in _runs) {
      if (existing.start.millisecondsSinceEpoch == startMs && existing.id != run.id) {
        return false;
      }
    }
    final ok = await store.save(run);
    if (!ok) return false;
    final summary = RunSummary.of(run);
    _runs = List.unmodifiable(
      [summary, for (final existing in _runs) if (existing.id != summary.id) existing]
        ..sort((a, b) => b.start.compareTo(a.start)),
    );
    notifyListeners();
    return true;
  }

  Future<bool> deleteRun(String id) async {
    final store = _store;
    if (store == null) return false;
    final ok = await store.delete(id);
    if (!ok) return false;
    _runs = List.unmodifiable(_runs.where((run) => run.id != id));
    notifyListeners();
    return true;
  }

  Future<bool> clear({bool checkpoint = false}) async {
    final store = _store;
    var ok = true;
    if (store != null) ok = await store.clear(checkpoint: checkpoint);
    if (!ok) return false;
    _runs = const [];
    notifyListeners();
    return true;
  }

  String get digest => [
        for (final run in _runs)
          '${run.id}:${run.start.millisecondsSinceEpoch}:${run.movingSec}:${run.distanceM}',
      ].join('|');

  bool saveSession(LoggedSession session) {
    final kind = kindOfSession(session);
    final start = session.day.millisecondsSinceEpoch;
    for (final existing in _sessions()) {
      if (identical(existing, session)) continue;
      if (existing.day.millisecondsSinceEpoch == start && kindOfSession(existing) == kind) {
        return false;
      }
    }
    if (kind == ActivityKind.cardio) {
      for (final run in _runs) {
        if (run.start.millisecondsSinceEpoch == start) return false;
      }
    }
    _saveSession?.call(session);
    return true;
  }

  void deleteSession(LoggedSession session) => _deleteSession?.call(session);

  ActivityKind kindOfSession(LoggedSession session) =>
      session.exercises.isNotEmpty && session.exercises.every((e) => _isCardio(e.id))
          ? ActivityKind.cardio
          : ActivityKind.strength;

  List<ActivityEntry> activitiesOn(DateTime day) {
    final key = _day(day);
    final entries = <ActivityEntry>[
      for (final session in _sessions())
        if (_sameDay(session.day, key))
          StrengthEntry(session, kind: kindOfSession(session)),
      for (final run in _runs)
        if (_sameDay(run.start.toLocal(), key)) CardioEntry(run),
    ]..sort(_oldestFirst);
    return entries;
  }

  List<ActivityEntry> activitiesInMonth(DateTime month) {
    final entries = <ActivityEntry>[
      for (final session in _sessions())
        if (_inMonth(session.day, month))
          StrengthEntry(session, kind: kindOfSession(session)),
      for (final run in _runs)
        if (_inMonth(run.start.toLocal(), month)) CardioEntry(run),
    ]..sort(_newestFirst);
    return entries;
  }

  List<ActivityEntry> activitiesInRange(DateTime from, DateTime to) {
    final start = _day(from);
    final end = _day(to);
    final entries = <ActivityEntry>[
      for (final session in _sessions())
        if (!_day(session.day).isBefore(start) && _day(session.day).isBefore(end))
          StrengthEntry(session, kind: kindOfSession(session)),
      for (final run in _runs)
        if (!_day(run.start.toLocal()).isBefore(start) &&
            _day(run.start.toLocal()).isBefore(end))
          CardioEntry(run),
    ]..sort(_newestFirst);
    return entries;
  }

  List<ActivityEntry> activitiesInWeek(DateTime day, {int weekStartDay = DateTime.monday}) {
    final key = _day(day);
    final start = key.subtract(Duration(days: (key.weekday - weekStartDay + 7) % 7));
    return activitiesInRange(start, start.add(const Duration(days: 7)));
  }

  ActivityEntry? activityById(String id) {
    final separator = id.indexOf(':');
    if (separator < 0) return null;
    final ms = int.tryParse(id.substring(separator + 1));
    if (ms == null) return null;
    final start = DateTime.fromMillisecondsSinceEpoch(ms);
    for (final entry in activitiesOn(start)) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Set<DateTime> get activityDays => {
        for (final session in _sessions()) _day(session.day),
        for (final run in _runs) _day(run.start.toLocal()),
      };

  Set<DateTime> trainedDaysInMonth(DateTime month) => {
        for (final entry in activitiesInMonth(month)) entry.day,
      };

  List<LoggedSession> strengthSessionsInRange(DateTime from, DateTime to) {
    final start = _day(from);
    final end = _day(to);
    return [
      for (final session in _sessions())
        if (!_day(session.day).isBefore(start) &&
            _day(session.day).isBefore(end) &&
            kindOfSession(session) == ActivityKind.strength)
          session,
    ];
  }

  StrengthTotals strengthTotalsInRange(DateTime from, DateTime to) {
    var sessions = 0;
    var sets = 0;
    var volume = 0.0;
    for (final session in strengthSessionsInRange(from, to)) {
      sessions++;
      sets += session.setCount;
      volume += session.volume;
    }
    return StrengthTotals(sessions: sessions, sets: sets, volume: volume);
  }

  DateTime? get earliestActivityDay {
    final days = activityDays;
    if (days.isEmpty) return null;
    return days.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  SummaryMetrics metricsOn(DateTime day) => SummaryMetrics.of(activitiesOn(day));

  SummaryMetrics metricsInMonth(DateTime month) =>
      SummaryMetrics.of(activitiesInMonth(month));

  SummaryMetrics metricsInRange(DateTime from, DateTime to) =>
      SummaryMetrics.of(activitiesInRange(from, to));

  double? get totalDistanceM {
    final metrics = SummaryMetrics.of(
      activitiesInRange(DateTime(2000), DateTime.now().add(const Duration(days: 1))),
    );
    return metrics[ActivityMetric.distance]?.toDouble();
  }

  double? distanceInYear(int year) {
    final metrics = SummaryMetrics.of(activitiesInRange(DateTime(year), DateTime(year + 1)));
    return metrics[ActivityMetric.distance]?.toDouble();
  }

  MonthTotals monthTotals(DateTime month) {
    var workouts = 0;
    var seconds = 0;
    var sets = 0;
    var volume = 0.0;
    for (final entry in activitiesInMonth(month)) {
      workouts++;
      seconds += entry.durationSec;
      if (entry is StrengthEntry && entry.kind == ActivityKind.strength) {
        sets += entry.session.setCount;
        volume += entry.session.volume;
      }
    }
    return MonthTotals(workouts: workouts, seconds: seconds, sets: sets, volume: volume);
  }

  static DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _inMonth(DateTime date, DateTime month) =>
      date.year == month.year && date.month == month.month;

  static int _oldestFirst(ActivityEntry a, ActivityEntry b) => a.start.compareTo(b.start);

  static int _newestFirst(ActivityEntry a, ActivityEntry b) => b.start.compareTo(a.start);
}
