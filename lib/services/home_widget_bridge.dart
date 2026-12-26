import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

import '../l10n/l10n.dart';
import '../log/training_log.dart';
import '../models/exercise.dart';
import '../runs/model/run_session.dart';
import '../runs/store/run_store.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../widgets/home_widget_views.dart';
import 'nutrition_widgets.dart';

class HomeWidgetBridge {
  HomeWidgetBridge._();

  static const _pkg = 'com.gymmane.app';
  static const appGroup = 'group.com.gymmane.app';
  static const heatmapKey = 'heatmap_img';
  static const statsKey = 'stats_img';
  static const bodyKey = 'body_img';
  static const todayKey = 'today_img';
  static const todayPlanKey = 'today_plan_img';
  static const todayRestKey = 'today_rest_img';
  static const weekKey = 'week_img';
  static const weekFreshKey = 'week_fresh_img';
  static const darkKey = 'widget_dark';
  static const themeKey = 'widget_theme';
  static const bodyDays = 7;
  static bool get _ios => !kIsWeb && Platform.isIOS;
  static bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  static bool _groupReady = false;
  static Timer? _debounce;
  static Future<void>? _job;
  static String? _allPainted;
  static final Set<String> _forced = {};

  static void update() {
    if (!_supported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), _run);
  }

  static Future<void> _run() async {
    while (_job != null) {
      await _job;
    }
    final job = _paint();
    _job = job;
    try {
      await job;
    } finally {
      _job = null;
    }
  }

  static Future<void> updateNow({String? provider}) {
    if (provider != null) _forced.add(provider);
    _debounce?.cancel();
    return _run();
  }

  static Future<void> _paint() async {
    try {
      final today = _stamp(DateTime.now());
      final everyone = _allPainted != today;
      final installed = _ios || everyone
          ? null
          : {
              ..._forced,
              for (final w in await HomeWidget.getInstalledWidgets()) w.androidClassName?.split('.').last,
            };
      _forced.clear();
      if (installed != null && installed.isEmpty) return;
      bool wants(String provider) => installed == null || installed.contains(provider);
      if (_ios && !_groupReady) {
        await HomeWidget.setAppGroupId(appGroup);
        _groupReady = true;
      }
      final pref = fit.themePref;
      final darkColors = pref == 'amoled' ? GymColors.amoled : GymColors.dark;
      final day = pref == 'dark' || pref == 'amoled' ? darkColors : GymColors.light;
      final night = pref == 'light' ? GymColors.light : darkColors;
      final framed = !_ios;
      const heatmapSize = Size(320, 150);
      const statsSize = Size(155, 155);
      final bodySize = _ios ? const Size(320, 336) : const Size(320, 220);
      final todaySize = _ios ? const Size(155, 155) : const Size(120, 120);
      const weekSize = Size(320, 150);
      final week = [for (var i = 0; i < 7; i++) fit.isDayDone(i) && !fit.isDayPartial(i)];
      final levels = fit.heatmapWeeksFor(26);
      final heat = fit.muscleHeatOver(bodyDays);
      final plannedToday = fit.todayRoutine != null;

      final views = <(String, String, Size, Widget Function(GymColors))>[
        (
          'HeatmapWidgetProvider',
          heatmapKey,
          heatmapSize,
          (gc) => HeatmapWidgetView(
                gc: gc,
                levels: levels,
                streak: fit.currentStreak,
                size: heatmapSize,
                framed: framed,
              ),
        ),
        (
          'StatsWidgetProvider',
          statsKey,
          statsSize,
          (gc) => StatsWidgetView(
                gc: gc,
                streak: fit.currentStreak,
                sessionsThisWeek: fit.daysDoneThisWeek,
                goalPct: fit.goalPct,
                size: statsSize,
                framed: framed,
              ),
        ),
        (
          'BodyWidgetProvider',
          bodyKey,
          bodySize,
          (gc) => BodyWidgetView(
                gc: gc,
                intensity: heat,
                days: bodyDays,
                size: bodySize,
                framed: framed,
              ),
        ),
        (
          'TodayWidgetProvider',
          todayKey,
          todaySize,
          (gc) => TodayWidgetView(
                gc: gc,
                done: fit.todayPlanDone,
                planned: plannedToday,
                rest: !plannedToday,
                streak: fit.currentStreak,
                size: todaySize,
                framed: framed,
              ),
        ),
        for (final (key, planned, rest) in [
          (todayPlanKey, true, false),
          (todayRestKey, false, true),
        ])
          (
            'TodayWidgetProvider',
            key,
            todaySize,
            (gc) => TodayWidgetView(
                  gc: gc,
                  done: false,
                  planned: planned,
                  rest: rest,
                  streak: 0,
                  size: todaySize,
                  framed: framed,
                ),
          ),
        (
          'WeekWidgetProvider',
          weekKey,
          weekSize,
          (gc) => WeekWidgetView(gc: gc, done: week, goal: fit.weeklyTarget, size: weekSize, framed: framed),
        ),
        (
          'WeekWidgetProvider',
          weekFreshKey,
          weekSize,
          (gc) => WeekWidgetView(
                gc: gc,
                done: List.filled(7, false),
                goal: fit.weeklyTarget,
                size: weekSize,
                framed: framed,
              ),
        ),
      ];
      if (_ios) {
        for (final (provider, key, size, build) in views) {
          if (!wants(provider)) continue;
          await _render(build(day), key, size);
          if (!identical(day, night)) {
            await _render(build(night), '${key}_night', size);
          } else {
            final path = await HomeWidget.getWidgetData<String>(key);
            if (path != null) await HomeWidget.saveWidgetData<String>('${key}_night', path);
          }
        }
      }
      if (!_ios) await _saveAndroidNative(plannedToday, week, levels, heat);
      final now = DateTime.now();
      if (everyone) _allPainted = today;
      await HomeWidget.saveWidgetData<String>('today_stamp', _stamp(now));
      final plan = [
        for (var d = 1; d <= 7; d++) fit.routineOn(now.add(Duration(days: d - now.weekday))) != null ? '1' : '0',
      ];
      await HomeWidget.saveWidgetData<String>('today_week', plan.join());
      await HomeWidget.saveWidgetData<String>('week_start', _stamp(fit.weekStartDate));
      await HomeWidget.saveWidgetData<String>('week_first', '${fit.weekStartDay}');
      await HomeWidget.saveWidgetData<String>('week_done', [for (final d in week) d ? '1' : '0'].join());
      await HomeWidget.saveWidgetData<String>(
          'week_geo', WeekWidgetView.geometry(weekSize, framed: framed).map((v) => v.toStringAsFixed(5)).join(','));
      await HomeWidget.saveWidgetData<String>('week_ring', _hex(day.ember));
      await HomeWidget.saveWidgetData<String>('week_ring_night', _hex(night.ember));
      if (_ios) {
        await HomeWidget.saveWidgetData<bool>(darkKey, fit.dark);
        await HomeWidget.saveWidgetData<String>(themeKey, pref);
      }

      for (final (android, ios) in const [
        ('HeatmapWidgetProvider', 'HeatmapWidget'),
        ('BodyWidgetProvider', 'BodyWidget'),
        ('TodayWidgetProvider', 'TodayWidget'),
        ('StatsWidgetProvider', 'StatsWidget'),
        ('WeekWidgetProvider', 'WeekWidget'),
      ]) {
        if (wants(android)) await _reload(android, ios);
      }
      if (!_ios) {
        for (final android in NutritionWidgets.providers) {
          if (wants(android)) await _reload(android, android);
        }
        for (final android in const [
          'RunTodayWidgetProvider',
          'WeekRunWidgetProvider',
          'NextWorkoutWidgetProvider',
        ]) {
          if (wants(android)) await _reloadAndroid(android);
        }
      }
    } catch (e) {
      debugPrint('HomeWidgetBridge.update falló: $e');
    }
  }

  static Future<void> _saveAndroidNative(
      bool plannedToday, List<bool> week, List<int> levels, Map<String, double> heat) async {
    final now = DateTime.now();
    final data = androidNativeStrings(now: now, plannedToday: plannedToday, week: week, levels: levels, heat: heat);
    final next = _nextWorkout(now);
    data.addAll(androidRunStrings(
      now: now,
      runs: TrainingLog.instance.runs,
      weekStart: fit.weekStartDate,
      todayIndex: fit.todayIndex,
      splits: await _todayRunSplits(now),
      nextName: next?.name,
      nextWhen: next?.when,
      noneLabel: t.none,
    ));
    for (final e in data.entries) {
      await HomeWidget.saveWidgetData<String>(e.key, e.value);
    }
  }

  static DateTime _dayOf(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal(), y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }

  static RunSummary? _todayRun(DateTime now) {
    final today = TrainingLog.instance.runs
        .where((r) => r.sport == RunSport.run && _sameDay(r.start, now))
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    return today.isEmpty ? null : today.first;
  }

  static Future<List<int>> _todayRunSplits(DateTime now) async {
    final run = _todayRun(now);
    if (run == null) return const [];
    try {
      final session = await RunStore.instance.load(run.id);
      if (session == null) return const [];
      final paces = <int>[];
      for (final s in session.splits) {
        if (s.distM <= 0 || s.durSec <= 0) continue;
        final pace = (s.durSec / (s.distM / 1000)).round();
        if (pace > 0 && pace < 3600) paces.add(pace);
      }
      if (paces.length <= 7) return paces;
      final step = paces.length / 7;
      return [for (var i = 0; i < 7; i++) paces[(i * step).floor().clamp(0, paces.length - 1)]];
    } catch (_) {
      return const [];
    }
  }

  static ({String name, String when})? _nextWorkout(DateTime now) {
    final today = _dayOf(now);
    for (var offset = 0; offset < 8; offset++) {
      final day = today.add(Duration(days: offset));
      final list = offset == 0 ? fit.pendingRoutinesOn(day) : fit.routinesOn(day);
      if (list.isEmpty) continue;
      final r = offset == 0 ? list.first : (fit.routineOn(day) ?? list.first);
      final name = r.name.trim().isEmpty ? t.newRoutineName : r.name.trim();
      final when = offset == 0 ? t.today : t.weekdayShort(day.weekday);
      return (name: name, when: when);
    }
    return null;
  }

  static String _runTime(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    return h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}'
        : '$m:${sec.toString().padLeft(2, '0')}';
  }

  static String _pace(double secPerKm) {
    final s = secPerKm.round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  static Map<String, String> androidRunStrings({
    required DateTime now,
    required List<RunSummary> runs,
    required DateTime weekStart,
    required int todayIndex,
    List<int> splits = const [],
    String? nextName,
    String? nextWhen,
    String noneLabel = 'None',
  }) {
    final out = <String, String>{};
    void put(String k, String v) => out[k] = v;
    put('w_run_title', t.widgetRunToday);
    final todayRuns = runs
        .where((r) => r.sport == RunSport.run && _sameDay(r.start, now))
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    final tr = todayRuns.isEmpty ? null : todayRuns.first;
    if (tr != null) {
      put('w_run_state', 'done');
      put('w_run_distance', (tr.distanceM / 1000).toStringAsFixed(1));
      put('w_run_unit', t.runKm);
      put('w_run_time', _runTime(tr.movingSec));
      put('w_run_pace', tr.distanceM > 0 && tr.movingSec > 0 ? '${_pace(tr.movingSec / (tr.distanceM / 1000))} /${t.runKm}' : '—');
      put('w_run_splits', splits.join(','));
    } else {
      put('w_run_state', 'rest');
      put('w_run_rest', t.widgetRunRest);
      put('w_run_action', '${t.runStartTitle} →');
      put('w_run_splits', '');
    }
    final days = [for (var i = 0; i < 7; i++) _dayOf(weekStart.add(Duration(days: i)))];
    final km = List<double>.filled(7, 0);
    var count = 0;
    for (final r in runs) {
      if (r.sport != RunSport.run) continue;
      final d = _dayOf(r.start);
      final i = days.indexWhere((x) => x == d);
      if (i < 0) continue;
      km[i] += r.distanceM / 1000;
      count++;
    }
    final total = km.fold<double>(0, (a, b) => a + b);
    put('w_weekrun_title', t.thisWeek);
    put('w_weekrun_km', total.toStringAsFixed(1));
    put('w_weekrun_unit', t.runKm);
    put('w_weekrun_runs', '$count');
    put('w_weekrun_runs_label', t.runsTitle);
    put('w_weekrun_bars', km.map((v) => v.toStringAsFixed(2)).join(','));
    put('w_weekrun_today', '$todayIndex');
    put('w_next_title', t.nextWorkout);
    put('w_next_name', nextName ?? noneLabel);
    put('w_next_when', nextWhen ?? '');
    return out;
  }

  static Map<String, String> androidNativeStrings({
    required DateTime now,
    required bool plannedToday,
    required List<bool> week,
    required List<int> levels,
    required Map<String, double> heat,
  }) {
    final out = <String, String>{};
    void put(String k, String v) => out[k] = v;
    put('widget_scheme', fit.widgetScheme);
    final streak = fit.currentStreak;
    put('w_today_symbol', fit.todayPlanDone ? '✓' : (plannedToday ? '→' : '☕'));
    put('w_today_label', t.today);
    put('w_today_streak', streak > 0 ? t.daysShort(streak) : '');
    final weekCount = week.where((d) => d).length;
    final weekGoal = fit.weeklyTarget;
    var todayIndex = -1;
    for (var i = 0; i < 7; i++) {
      if (fit.weekdayAt(i) == now.weekday) todayIndex = i;
    }
    put('w_week_title', t.thisWeek);
    put('w_week_count', '$weekCount');
    put('w_week_goal', '/ $weekGoal');
    put('w_week_progress', '${weekGoal <= 0 ? 0 : (weekCount / weekGoal * 100).round().clamp(0, 100)}');
    put('w_week_labels', [for (var i = 0; i < 7; i++) t.weekdayInitial(fit.weekdayAt(i))].join('|'));
    put('w_week_done', week.map((d) => d ? '1' : '0').join());
    put('w_week_today', '$todayIndex');
    final active = levels.where((l) => l > 0).length;
    final totalDays = levels.where((l) => l >= 0).length;
    put('w_heat_title', t.activityLabel);
    put('w_heat_streak', streak > 0 ? t.daysShort(streak) : '');
    put('w_heat_active', '$active');
    put('w_heat_unit', t.daysUnit(active));
    put('w_heat_progress', '${totalDays <= 0 ? 0 : (active / totalDays * 100).round().clamp(0, 100)}');
    put('w_heat_caption', '$active / $totalDays');
    put('w_stats_title', t.streakCaps);
    put('w_stats_streak', '$streak');
    put('w_stats_unit', t.daysUnit(streak));
    put('w_stats_sessions', '${fit.daysDoneThisWeek}');
    put('w_stats_sessions_label', t.thisWeek);
    put('w_stats_goal', '${fit.goalPct}%');
    put('w_stats_goal_label', t.goal);
    final trained = heat.entries.where((e) => e.value > 0.05).toList()..sort((a, b) => b.value.compareTo(a.value));
    put('w_body_title', t.muscleMap);
    put('w_body_days', t.daysShort(bodyDays));
    put('w_body_count', '${trained.length}/${kMuscles.length}');
    put('w_body_unit', '');
    put('w_body_progress', '${(trained.length / kMuscles.length * 100).round().clamp(0, 100)}');
    put('w_body_top', trained.take(3).map((e) => muscleLabel(e.key)).join(' · '));
    put('w_body_intensity', heat.entries.map((e) => '${e.key}:${e.value.toStringAsFixed(3)}').join(','));
    final g = fit.goalsFor(now);
    final total = fit.totalOn(now);
    final kj = fit.useKj;
    int energy(num kcal) => (kj ? kcal * 4.184 : kcal).round();
    final unit = kj ? 'kJ' : 'kcal';
    final off = fit.nutritionBeta ? '' : t.widgetNutritionOff;
    put('w_kcal_title', t.kcalLabel);
    put('w_kcal_value', '${energy(total.kcal)}');
    put('w_kcal_goal', '/ ${energy(g.kcal)} $unit');
    put('w_kcal_progress', '${g.kcal <= 0 ? 0 : (total.kcal / g.kcal * 100).round().clamp(0, 100)}');
    put('w_kcal_msg', off);
    put('w_kcal_p_label', t.macroProtein);
    put('w_kcal_p_value', '${total.protein.round()}/${g.protein} g');
    put('w_kcal_p_goal', '${g.protein}');
    put('w_kcal_p_bar', '${g.protein <= 0 ? 0 : (total.protein / g.protein * 100).round().clamp(0, 100)}');
    put('w_kcal_c_label', t.macroCarbs);
    put('w_kcal_c_value', '${total.carbs.round()}/${g.carbs} g');
    put('w_kcal_c_goal', '${g.carbs}');
    put('w_kcal_c_bar', '${g.carbs <= 0 ? 0 : (total.carbs / g.carbs * 100).round().clamp(0, 100)}');
    put('w_kcal_f_label', t.macroFat);
    put('w_kcal_f_value', '${total.fat.round()}/${g.fat} g');
    put('w_kcal_f_goal', '${g.fat}');
    put('w_kcal_f_bar', '${g.fat <= 0 ? 0 : (total.fat / g.fat * 100).round().clamp(0, 100)}');
    final shake = fit.shakeFood;
    final shakeStep = shake == null ? 0 : shake.macros.protein.round();
    put('nutri_on', fit.nutritionBeta ? '1' : '0');
    put('nutri_day', _stamp(now));
    put('nutri_dec', decimalSeparator);
    put('nutri_msg', off);
    put('water_title', t.waterLabel);
    put('water_value', '${fit.waterOn(now)}');
    put('water_goal', '${g.waterMl}');
    put('water_step', '${g.glassMl}');
    put('water_mode', fit.isLb ? 'oz' : 'L');
    put('water_goal_display', fit.waterLabel(g.waterMl));
    put('water_pill', '+ ${fit.waterLabel(g.glassMl)}');
    put('protein_title', t.macroProtein);
    put('protein_value', '${total.protein.round()}');
    put('protein_goal', '${g.protein}');
    put('protein_step', '$shakeStep');
    put('protein_mode', 'g');
    put('protein_food', shake?.id ?? '');
    put('protein_goal_display', '${g.protein} g');
    put('protein_pill', shake == null ? t.widgetPickShake : '+ $shakeStep g');
    return out;
  }

  static String _stamp(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

  static Future<void> _render(Widget view, String key, Size size) =>
      HomeWidget.renderFlutterWidget(view, key: key, logicalSize: size, pixelRatio: 3);

  static Future<void> _reload(String android, String ios) => HomeWidget.updateWidget(
        qualifiedAndroidName: '$_pkg.$android',
        iOSName: ios,
      );

  static Future<void> _reloadAndroid(String android) => HomeWidget.updateWidget(
        qualifiedAndroidName: '$_pkg.$android',
      );
}
