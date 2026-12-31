part of 'fit_state.dart';

mixin HealthState on FitCore {
  static const healthDays = 30;

  final Set<HealthMetric> healthShown = {};
  final List<HealthMetric> healthPinned = [];
  Set<HealthMetric> healthGranted = {};
  final Set<HealthMetric> healthFailed = {};
  final Map<HealthMetric, Map<String, List<double>>> healthByDay = {};
  Future<void>? _healthRunning;
  bool hcWeights = false;
  bool hcHeart = false;
  bool hcWrite = false;
  final Set<int> hcSeenWeights = {};

  Future<bool> setHcWrite(bool on) async {
    if (on) {
      final granted = await HealthMetrics.grantedKeys();
      if (!granted.contains('writeWorkouts') || !granted.contains('writeDistance')) {
        await HealthMetrics.requestKeys(['writeWorkouts', 'writeDistance']);
        final after = await HealthMetrics.grantedKeys();
        if (!after.contains('writeWorkouts') || !after.contains('writeDistance')) {
          notifyListeners();
          return false;
        }
      }
    }
    hcWrite = on;
    _persist();
    notifyListeners();
    if (on) _backfillWorkouts();
    return true;
  }

  bool _backfilling = false;

  Future<void> _backfillWorkouts() async {
    if (_backfilling) return;
    _backfilling = true;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final since = DateTime.now().subtract(const Duration(days: 30));
      for (final s in sessions.where((s) => s.date.isAfter(since)).toList()) {
        if (!hcWrite) break;
        await _sendWorkout(s);
      }
      for (final summary in TrainingLog.instance.runs
          .where((r) => r.start.toLocal().isAfter(since))
          .toList()) {
        if (!hcWrite) break;
        final run = await RunStore.instance.load(summary.id);
        if (run != null) await healthSaveRun(run, update: true);
      }
    } finally {
      _backfilling = false;
    }
  }

  static String healthWorkoutId(LoggedSession s) => 'gymmane-${s.date.millisecondsSinceEpoch}';

  String healthWorkoutType(LoggedSession s) {
    if (s.exercises.isEmpty || s.exercises.any((e) => countsForMuscles(e.id))) return 'strength';
    final id = s.exercises.first.id.toLowerCase();
    if (kSportIcons.containsKey(id)) return id;
    bool has(List<String> words) => words.any(id.contains);
    if (has(['treadmill'])) return 'treadmill';
    if (has(['run', 'jog', 'sprint'])) return 'running';
    if (has(['walk', 'hike'])) return 'walking';
    if (has(['stationary', 'spin', 'assault', 'air-bike', 'airbike'])) return 'stationaryBike';
    if (has(['bike', 'cycl'])) return 'biking';
    if (has(['row'])) return 'rowing';
    if (has(['elliptical'])) return 'elliptical';
    if (has(['stair', 'step-mill', 'stepmill'])) return 'stairs';
    if (has(['swim'])) return 'swimming';
    return 'other';
  }

  String healthWorkoutNotes(LoggedSession s) {
    final text = s.exercises.map((e) => t.catalogName(e.id, e.name)).join(' · ');
    return text.length > 500 ? '${text.substring(0, 497)}…' : text;
  }

  Future<bool> _sendWorkout(LoggedSession s) async {
    if (!hcWrite || s.durationSec <= 0) return false;
    final title = s.name?.trim().isNotEmpty == true ? s.name!.trim() : t.healthWorkoutTitle;
    return HealthMetrics.writeWorkout(
      id: healthWorkoutId(s),
      start: s.day,
      end: s.date,
      type: healthWorkoutType(s),
      title: title,
      notes: healthWorkoutNotes(s),
    );
  }

  @override
  void healthSave(LoggedSession s) {
    if (hcWrite) _sendWorkout(s);
  }

  Future<RunSession> healthSaveRun(RunSession run, {bool update = false}) async {
    // Imported runs (GPX/TCX from other apps) are never written back: the
    // source app owns that record, mirroring the migratedFrom guard.
    if (!hcWrite || run.migratedFrom != null || run.source == RunSource.imported) return run;
    if (run.hcRecordId != null && !update) return run;
    final id = run.hcRecordId ?? 'gymmane-run-${run.start.millisecondsSinceEpoch}';
    final ok = await HealthMetrics.writeRun(
      id: id,
      start: run.start,
      end: run.end,
      type: run.sport == RunSport.ride
          ? 'biking'
          : run.source == RunSource.manual
              ? 'treadmill'
              : 'running',
      title: run.name.trim().isEmpty ? t.healthWorkoutTitle : run.name.trim(),
      distanceM: run.distanceM,
      manual: run.source == RunSource.manual,
    );
    return ok && run.hcRecordId == null ? run.withHcRecordId(id) : run;
  }

  Future<void> healthForgetRun(RunSession run) async {
    final id = run.hcRecordId;
    if (id != null) await HealthMetrics.deleteRun(id);
  }

  @override
  void healthForget(LoggedSession s) {
    HealthMetrics.deleteWorkout(healthWorkoutId(s));
  }

  Future<bool> setHcWeights(bool on) async {
    if (on && !(await HealthMetrics.grantedKeys()).contains('weight')) {
      await HealthMetrics.requestKeys(['weight']);
      if (!(await HealthMetrics.grantedKeys()).contains('weight')) {
        notifyListeners();
        return false;
      }
    }
    hcWeights = on;
    _persist();
    notifyListeners();
    if (on) refreshHealth();
    return true;
  }

  Future<bool> setHcHeart(bool on) async {
    if (on && !(await HealthMetrics.grantedKeys()).contains('workoutHr')) {
      await HealthMetrics.requestKeys(['workoutHr']);
      if (!(await HealthMetrics.grantedKeys()).contains('workoutHr')) {
        notifyListeners();
        return false;
      }
    }
    hcHeart = on;
    _persist();
    notifyListeners();
    if (on) refreshHealth();
    return true;
  }

  bool importWeighIns(List<List<double>> rows) {
    var added = false;
    for (final r in rows) {
      final at = DateTime.fromMillisecondsSinceEpoch(r[0].round());
      final kg = r[1];
      // The seen-key carries the value bucket as well as the minute, so two
      // distinct weigh-ins inside one calendar minute do not collide. And
      // the duplicate check runs before the key is consumed: a weigh-in
      // skipped for duplicating a manual entry must stay importable if that
      // manual entry is later deleted. (Keys persisted by older versions are
      // bare minute numbers; the duplicate check below still backstops them.)
      final key = (r[0].round() ~/ 60000) * 100000 + (kg * 10).round();
      if (!kg.isFinite || kg < 20 || kg > 400 || hcSeenWeights.contains(key)) continue;
      final dup = bodyweight.any((b) => (b.date.difference(at).inMinutes).abs() <= 120 && (b.kg - kg).abs() < 0.06);
      if (dup) continue;
      hcSeenWeights.add(key);
      bodyweight.add(BodyweightEntry(at, (kg * 100).round() / 100));
      added = true;
    }
    if (added) bodyweight.sort((a, b) => a.date.compareTo(b.date));
    return added;
  }

  bool applyWorkoutHeart(LoggedSession s, List<List<double>> samples) {
    final start = s.day.millisecondsSinceEpoch, end = s.date.millisecondsSinceEpoch;
    final bpm = [
      for (final r in samples)
        if (r[0] >= start && r[0] <= end && r[1] > 30 && r[1] < 240) r[1],
    ];
    if (bpm.length < 3) return false;
    s.hrAvg = (bpm.reduce((a, b) => a + b) / bpm.length).round();
    s.hrMax = bpm.reduce((a, b) => a > b ? a : b).round();
    return true;
  }

  Future<void> syncHealthExtras() async {
    if (!hcWeights && !hcHeart) return;
    final keys = await HealthMetrics.grantedKeys();
    final now = DateTime.now();
    var dirty = false;
    if (hcWeights && keys.contains('weight')) {
      final rows = await HealthMetrics.readKey('weight', now.subtract(const Duration(days: 30)), now);
      if (rows != null && importWeighIns(rows)) dirty = true;
    }
    if (hcHeart && keys.contains('workoutHr')) {
      final since = now.subtract(const Duration(days: 2));
      for (final s in sessions.where((s) => s.hrAvg == null && s.date.isAfter(since)).toList()) {
        final rows = await HealthMetrics.readKey('workoutHr', s.day, s.date);
        if (rows != null && applyWorkoutHeart(s, rows)) dirty = true;
      }
      for (final summary in TrainingLog.instance.runs
          .where((r) => r.avgHr == null && r.start.toLocal().isAfter(since))
          .toList()) {
        final run = await RunStore.instance.load(summary.id);
        if (run == null) continue;
        final rows = await HealthMetrics.readKey('workoutHr', run.start.toLocal(), run.end.toLocal());
        if (rows == null) continue;
        final samples = [
          for (final r in rows)
            if (r[0] >= run.start.millisecondsSinceEpoch &&
                r[0] <= run.end.millisecondsSinceEpoch &&
                r[1] > 30 &&
                r[1] < 240)
              HrSample(r[0].round(), r[1].round()),
        ];
        if (samples.length < 3) continue;
        final summaryHr = HrTracker.summarise(samples);
        final updated = run.withHr(avgHr: summaryHr.avg, maxHr: summaryHr.max, hr: samples);
        if (await TrainingLog.instance.saveRun(updated)) dirty = true;
      }
    }
    if (!dirty) return;
    _persist();
    notifyListeners();
  }

  List<HealthMetric> get healthMetrics => [for (final m in HealthMetric.values) if (healthShown.contains(m)) m];

  List<HealthMetric> get healthTop {
    final pinned = [for (final m in healthPinned) if (healthShown.contains(m)) m];
    if (pinned.isNotEmpty) return pinned;
    const preferred = [HealthMetric.sleep, HealthMetric.restingHr, HealthMetric.activeKcal];
    return [
      ...[for (final m in preferred) if (healthShown.contains(m)) m],
      ...[for (final m in healthMetrics) if (!preferred.contains(m)) m],
    ].take(3).toList();
  }

  void toggleHealthPin(HealthMetric m) {
    final current = healthTop;
    healthPinned
      ..clear()
      ..addAll(current);
    if (healthPinned.contains(m)) {
      if (healthPinned.length > 1) healthPinned.remove(m);
    } else {
      if (healthPinned.length >= 3) healthPinned.removeAt(0);
      healthPinned.add(m);
    }
    _persist();
    notifyListeners();
  }

  Future<bool> allowAllHealth() async {
    final missing = [for (final m in HealthMetric.values) if (!healthGranted.contains(m)) m.name];
    if (!(await HealthMetrics.grantedKeys()).contains('steps')) missing.add('steps');
    if (missing.isNotEmpty) {
      await HealthMetrics.requestKeys(missing);
      healthGranted = await HealthMetrics.granted();
    }
    if ((await HealthMetrics.grantedKeys()).contains('steps')) await stepsAllowed();
    final now = [for (final m in HealthMetric.values) if (healthGranted.contains(m)) m];
    if (now.isEmpty) {
      notifyListeners();
      return false;
    }
    healthShown.addAll(now);
    _persist();
    notifyListeners();
    await _healthRunning;
    await refreshHealth();
    return now.length == HealthMetric.values.length;
  }

  void loadHealth(Map<String, dynamic>? j) {
    hcWeights = j?['w'] == true;
    hcHeart = j?['hr'] == true;
    hcWrite = j?['wo'] == true;
    hcSeenWeights
      ..clear()
      ..addAll([for (final k in (j?['seen'] as List?) ?? const []) if (k is num) k.toInt()]);
    final byName = HealthMetric.values.asNameMap();
    healthShown
      ..clear()
      ..addAll([for (final k in (j?['on'] as List?) ?? const []) ?byName[k]]);
    healthPinned
      ..clear()
      ..addAll([for (final k in (j?['pin'] as List?) ?? const []) ?byName[k]]);
    healthByDay.clear();
    ((j?['days'] as Map?) ?? const {}).forEach((k, v) {
      final m = byName[k];
      if (m == null || v is! Map) return;
      healthByDay[m] = v.map((d, xs) => MapEntry(d as String, [for (final x in xs as List) (x as num).toDouble()]));
    });
  }

  Map<String, dynamic> healthJson() => {
        if (healthShown.isNotEmpty) 'on': [for (final m in healthMetrics) m.name],
        if (healthPinned.isNotEmpty) 'pin': [for (final m in healthPinned) m.name],
        if (healthByDay.isNotEmpty) 'days': {for (final e in healthByDay.entries) e.key.name: e.value},
        if (hcWeights) 'w': true,
        if (hcHeart) 'hr': true,
        if (hcWrite) 'wo': true,
        if (hcSeenWeights.isNotEmpty) 'seen': [...hcSeenWeights.toList()..sort()].reversed.take(400).toList(),
      };

  List<double>? healthOnDay(HealthMetric m, DateTime day) => healthByDay[m]?[HealthMetrics.dayKey(day)];

  bool pruneUngranted(Set<HealthMetric> granted) {
    var removed = false;
    for (final metric in healthByDay.keys.toList()) {
      if (!granted.contains(metric)) {
        healthByDay.remove(metric);
        removed = true;
      }
    }
    return removed;
  }

  ({int minutes, DateTime? wake})? get sleepLastNight {
    final values = healthOnDay(HealthMetric.sleep, DateTime.now());
    if (values == null || values.isEmpty) return null;
    final wake = values.length > 1 ? DateTime.fromMillisecondsSinceEpoch(values[1].round()) : null;
    return (minutes: values.first.round(), wake: wake);
  }

  bool get sleepAvailable => healthShown.contains(HealthMetric.sleep) && sleepLastNight != null;

  ({DateTime day, List<double> values})? healthLatest(HealthMetric m) {
    final days = healthByDay[m];
    if (days == null || days.isEmpty) return null;
    final key = days.keys.reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    return (day: DateTime.parse(key), values: days[key]!);
  }

  List<DateTime> healthLastDays(int n) {
    final now = DateTime.now();
    return [for (var i = n - 1; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
  }

  List<double?> healthSeries(HealthMetric m, int n) =>
      [for (final d in healthLastDays(n)) healthOnDay(m, d)?.first];

  Future<void> refreshHealth() => _healthRunning ??= () async {
        await _syncHealth();
        await syncHealthExtras();
      }()
          .whenComplete(() => _healthRunning = null);

  Future<void> _syncHealth() async {
    if (healthShown.isEmpty) return;
    final granted = await HealthMetrics.granted();
    var dirty = !setEquals(granted, healthGranted);
    healthGranted = granted;
    if (pruneUngranted(granted)) dirty = true;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - healthDays + 1);
    final to = DateTime(now.year, now.month, now.day + 1);
    for (final m in healthMetrics) {
      if (!granted.contains(m)) continue;
      final rows = await HealthMetrics.read(m, from, to);
      if (rows == null) {
        dirty |= healthFailed.add(m);
        continue;
      }
      dirty |= healthFailed.remove(m);
      final days = HealthMetrics.byDay(m, rows);
      if (_sameDays(healthByDay[m], days)) continue;
      healthByDay[m] = days;
      dirty = true;
    }
    if (!dirty) return;
    _persist();
    notifyListeners();
  }

  static bool _sameDays(Map<String, List<double>>? a, Map<String, List<double>> b) {
    if (a == null || a.length != b.length) return false;
    for (final e in b.entries) {
      final o = a[e.key];
      if (o == null || !listEquals(o, e.value)) return false;
    }
    return true;
  }

  Future<bool> setHealthMetric(HealthMetric m, bool on) async {
    if (on && !healthGranted.contains(m)) {
      final ok = await HealthMetrics.request([m]);
      healthGranted = await HealthMetrics.granted();
      if (!ok && !healthGranted.contains(m)) {
        notifyListeners();
        return false;
      }
    }
    if (on) {
      healthShown.add(m);
    } else {
      healthShown.remove(m);
      healthByDay.remove(m);
    }
    _persist();
    notifyListeners();
    if (on) {
      await _healthRunning;
      await refreshHealth();
    }
    return true;
  }
}
