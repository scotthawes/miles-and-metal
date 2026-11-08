part of 'fit_state.dart';

typedef ReportLift = ({String id, String name, int sessions, int sets, double volume, double best, double? change});
typedef ReportRecord = ({String id, String name, double kg, DateTime date});
typedef ReportFood = ({int days, double kcal, double protein, double carbs, double fat, int waterMl});

class RangeReport {
  RangeReport({
    required this.from,
    required this.to,
    required this.activities,
    required this.hasStrength,
    required this.sets,
    required this.volume,
    required this.minutes,
    required this.activeDays,
    required this.lifts,
    required this.records,
    required this.muscles,
    this.distanceM,
    this.weightFrom,
    this.weightTo,
    this.food,
    this.sleep,
    this.energy,
    this.prev,
  });

  final DateTime from;
  final DateTime to;
  final int activities;
  final bool hasStrength;
  final int sets;
  final double volume;
  final int minutes;
  final int activeDays;
  final double? distanceM;
  final List<ReportLift> lifts;
  final List<ReportRecord> records;
  final List<({String muscle, double sets})> muscles;
  final double? weightFrom;
  final double? weightTo;
  final ReportFood? food;
  final double? sleep;
  final double? energy;
  final ({int activities, int sets, double volume})? prev;

  int get days => to.difference(from).inDays + 1;
  double get perWeek => activities / math.max(1, days) * 7;
  bool get empty => activities == 0 && food == null && weightFrom == null;
}

mixin ReportState on FitCore, ToolsState, LibraryState, SettingsState, TimelineState, StatsState, NutritionState {
  RangeReport rangeReport(DateTime from, DateTime to) {
    final a = _dayKey(from), b = _dayKey(to);
    final end = shiftDays(b, 1);
    bool inside(DateTime d) => !d.isBefore(a) && d.isBefore(end);
    final picked = [for (final s in sessions) if (inside(s.day)) s];
    final strength = TrainingLog.instance.strengthSessionsInRange(a, end);
    final totals = TrainingLog.instance.strengthTotalsInRange(a, end);
    final metrics = TrainingLog.instance.metricsInRange(a, end);
    final activities = (metrics[ActivityMetric.activityCount] ?? 0).toInt();
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final distance = metrics[ActivityMetric.distance]?.toDouble();

    final perLift = <String, List<(DateTime, LoggedExercise)>>{};
    for (final s in strength) {
      for (final e in s.exercises) {
        if (e.workingSets.isEmpty) continue;
        (perLift[e.id] ??= []).add((s.date, e));
      }
    }

    final lifts = <ReportLift>[];
    final records = <ReportRecord>[];
    for (final MapEntry(key: id, value: list) in perLift.entries) {
      final ex = exerciseById(id);
      final name = ex == null ? list.first.$2.name : t.catalogName(ex.id, ex.name);
      final best = list.map((x) => x.$2.bestOneRm).fold(0.0, math.max);
      final first = list.first.$2.bestOneRm, last = list.last.$2.bestOneRm;
      lifts.add((
        id: id,
        name: name,
        sessions: list.length,
        sets: list.fold(0, (n, x) => n + x.$2.workingSets.length),
        volume: list.fold(0.0, (v, x) => v + x.$2.volume),
        best: best,
        change: list.length >= 2 && first > 0 && last > 0 ? (last / first - 1) * 100 : null,
      ));
      var before = 0.0;
      var seen = false;
      for (final s in sessions) {
        if (!s.day.isBefore(a)) break;
        for (final e in s.exercises) {
          if (e.id != id) continue;
          seen = true;
          before = math.max(before, e.topWeight);
        }
      }
      if (!seen) continue;
      (DateTime, double)? top;
      for (final (date, e) in list) {
        final w = e.topWeight;
        if (w > before && (top == null || w > top.$2)) top = (date, w);
      }
      if (top != null) records.add((id: id, name: name, kg: top.$2, date: top.$1));
    }
    lifts.sort((x, y) => y.sets.compareTo(x.sets));
    records.sort((x, y) => x.date.compareTo(y.date));

    final muscles = [
      for (final MapEntry(key: m, value: v) in muscleSetsBetween(a, b).entries)
        if (v > 0) (muscle: m, sets: v),
    ]..sort((x, y) => y.sets.compareTo(x.sets));

    final weights = [for (final w in bodyweight) if (inside(w.date)) w]..sort((x, y) => x.date.compareTo(y.date));

    ReportFood? food;
    if (nutritionBeta) {
      var n = 0;
      var water = 0;
      var total = Macros.zero;
      for (var d = a; !d.isAfter(b); d = shiftDays(d, 1)) {
        final list = entriesOn(d);
        if (list.isEmpty) continue;
        n++;
        total = total + totalOn(d);
        water += waterOn(d);
      }
      if (n > 0) {
        food = (
          days: n,
          kcal: total.kcal / n,
          protein: total.protein / n,
          carbs: total.carbs / n,
          fat: total.fat / n,
          waterMl: water ~/ n,
        );
      }
    }

    double? avg(Iterable<int?> v) {
      final l = v.nonNulls.toList();
      return l.isEmpty ? null : l.reduce((x, y) => x + y) / l.length;
    }

    final span = b.difference(a).inDays + 1;
    final pa = shiftDays(a, -span);
    final previous = TrainingLog.instance.strengthTotalsInRange(pa, a);
    final previousMetrics = TrainingLog.instance.metricsInRange(pa, a);
    final previousActivities = (previousMetrics[ActivityMetric.activityCount] ?? 0).toInt();

    return RangeReport(
      from: a,
      to: b,
      activities: activities,
      hasStrength: totals.present,
      sets: totals.sets,
      volume: totals.volume,
      minutes: seconds ~/ 60,
      activeDays: (metrics[ActivityMetric.trainedDays] ?? 0).toInt(),
      distanceM: distance,
      lifts: lifts,
      records: records,
      muscles: muscles,
      weightFrom: weights.isEmpty ? null : weights.first.kg,
      weightTo: weights.length < 2 ? null : weights.last.kg,
      food: food,
      sleep: avg(picked.map((s) => s.sleep)),
      energy: avg(picked.map((s) => s.energy)),
      prev: previousActivities == 0
          ? null
          : (
              activities: previousActivities,
              sets: previous.sets,
              volume: previous.volume,
            ),
    );
  }

  String reportWorkoutsCsv(RangeReport r) {
    final end = shiftDays(r.to, 1);
    return Store.instance.exportCsv(TrainingLog.instance.strengthSessionsInRange(r.from, end));
  }

  String reportNutritionCsv(RangeReport r) {
    final rows = StringBuffer('date,kcal,protein_g,carbs_g,fat_g,fiber_g,water_ml,foods\n');
    for (var d = r.from; !d.isAfter(r.to); d = shiftDays(d, 1)) {
      final list = entriesOn(d);
      final water = waterOn(d);
      if (list.isEmpty && water == 0) continue;
      final m = totalOn(d);
      String n(double v) => v.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
      rows.writeln([
        NutritionState._dk(d),
        m.kcal.round(),
        n(m.protein),
        n(m.carbs),
        n(m.fat),
        n(m.fiber),
        water,
        list.length,
      ].join(','));
    }
    return rows.toString();
  }
}
