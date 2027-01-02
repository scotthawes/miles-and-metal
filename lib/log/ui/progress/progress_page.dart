import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../log/activity_entry.dart';
import '../../../log/metrics.dart';
import '../../../log/training_log.dart';
import '../../../log/ui/cardio_progress.dart';
import '../../../log/ui/run_goal_card.dart';
import '../../../models/progress_shot.dart';
import '../../../models/workout.dart';
import '../../../screens/progress_screen.dart' show showBodyweightSheet, showDaySheet;
import '../../../screens/share_sheet.dart';
import '../../../services/media_store.dart';
import '../../../state/fit_state.dart';
import '../../../services/health_metrics.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/body_map.dart';
import '../../../widgets/charts.dart';
import '../../../widgets/entrance.dart';
import '../../../widgets/file_thumb.dart';
import '../../../widgets/glass.dart';
import '../../../widgets/health_cards.dart';
import '../../../widgets/muscle_radar.dart';
import '../../../widgets/progress/balance_card.dart';
import '../../../widgets/progress/log_bodyweight_sheet.dart';
import '../../../widgets/progress/muscle_map_card.dart';
import '../../../widgets/progress/pr_card.dart';
import '../../../widgets/progress/readiness_card.dart';
import '../../../widgets/progress/training_load_card.dart';
import '../../../widgets/progress/strength_card.dart';
import '../../../widgets/report_sheet.dart';
import '../../../widgets/timer_panel.dart' show clockLabel;
import '../../../widgets/ui_kit.dart';

enum ProgressView { all, strength, cardio }

final ValueNotifier<ProgressView> progressKind = ValueNotifier(ProgressView.all);

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ProgressView>(
        valueListenable: progressKind,
        builder: (context, kind, _) => _page(context, kind),
      );

  Widget _page(BuildContext context, ProgressView kind) {
    final gc = context.gc;
    final change = fit.volumeChangePct;
    final split = fit.muscleSplit;
    final prs = fit.personalRecords;
    final bw = fit.bodyweightSeries;
    final hasActivities = TrainingLog.instance.activityDays.isNotEmpty;
    final hasStrength = fit.hasStrengthSessions;

    return RiseScope(
      id: 'progress',
      child: SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: riseAll([
            Row(
              children: [
                Expanded(
                  child: Text(t.progressTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(30, weight: FontWeight.w800, color: gc.text, letterSpacing: -0.8, height: 1.1)),
                ),
                const SizedBox(width: 12),
                _headerActions(context, gc),
              ],
            ),
            const SizedBox(height: 14),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegToggle([
                SegOption(t.kindAll, kind == ProgressView.all,
                    () => progressKind.value = ProgressView.all),
                SegOption(t.kindStrength, kind == ProgressView.strength,
                    () => progressKind.value = ProgressView.strength),
                SegOption(t.kindCardio, kind == ProgressView.cardio,
                    () => progressKind.value = ProgressView.cardio),
              ]),
            ),
            const SizedBox(height: 18),
            if (!hasActivities && kind != ProgressView.cardio) ...[
              _setupCard(context, gc),
              const SizedBox(height: 12),
            ],
            _heroRow(context, gc, change, bw, kind),
            const SizedBox(height: 12),
            _consistency(context, gc),
            const SizedBox(height: 12),
            _totals(gc, kind),
            const SizedBox(height: 12),
            _sleep(gc),
            const SizedBox(height: 12),
            if (kind != ProgressView.cardio) ...[
              const MuscleMapCard(),
              if (hasStrength) ...[
                const SizedBox(height: 12),
                const MuscleRadarCard(),
              ],
            ],
            for (final block in _blocks(context, gc, bw, split, prs, kind)) ...[
              const SizedBox(height: 12),
              block,
            ],
            if (hasStrength && _missing.isNotEmpty) ...[
              const SizedBox(height: 12),
              _setupCard(context, gc),
            ],
          ]),
        ),
      ),
      ),
    );
  }

  Widget _headerActions(BuildContext context, GymColors gc) {
    Widget half(String label, VoidCallback onTap, List<Widget> children, EdgeInsets pad) => Semantics(
          button: true,
          label: label,
          child: Pressable(
            scale: 0.92,
            onTap: onTap,
            child: Padding(
              padding: pad,
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        );
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: gc.border.withValues(alpha: 0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (TrainingLog.instance.activityDays.isNotEmpty) ...[
          half(sentenceCase(t.historyTitle), fit.goHistory, [
            Icon(PhosphorIconsBold.clockCounterClockwise, size: 16, color: gc.textSecondary),
          ], const EdgeInsets.fromLTRB(14, 0, 12, 0)),
          Container(width: 1, height: 18, color: gc.border),
          half(t.reportTitle, () => showReportSheet(context), [
            Icon(PhosphorIconsBold.fileText, size: 16, color: gc.textSecondary),
          ], const EdgeInsets.fromLTRB(12, 0, 12, 0)),
          Container(width: 1, height: 18, color: gc.border),
        ],
        half(t.share, () => showShareSheet(context), [
          Icon(PhosphorIconsBold.export, size: 15, color: gc.accent),
          const SizedBox(width: 7),
          Text(sentenceCase(t.share), style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text)),
        ], EdgeInsets.fromLTRB(TrainingLog.instance.activityDays.isNotEmpty ? 12 : 14, 0, 16, 0)),
      ]),
    );
  }

  Widget _tile(
    GymColors gc, {
    required String label,
    required String value,
    String unit = '',
    String? note,
    Widget? chart,
    Widget? badge,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: FitText(label.toUpperCase(),
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            ),
            ?badge,
          ]),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                RollIn(value, style: AppTheme.f(28, weight: FontWeight.w800, color: gc.text)),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text(unit, style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary)),
                ],
              ],
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary)),
          ],
          if (chart != null) ...[
            const SizedBox(height: 12),
            chart,
          ],
        ],
      ),
      ),
    );
  }

  Widget _delta(GymColors gc, int pct) {
    final up = pct >= 0;
    final color = up ? gc.sage : gc.accent;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? PhosphorIconsBold.trendUp : PhosphorIconsBold.trendDown, size: 11, color: color),
      const SizedBox(width: 3),
      Text('${pct.abs()}%', style: AppTheme.f(11, weight: FontWeight.w700, color: color)),
    ]);
  }

  Widget _heroRow(BuildContext context, GymColors gc, int? change, List<double> bw, ProgressView kind) {
    final weight = fit.latestBodyweight;
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day + 1);
    final start = end.subtract(const Duration(days: 30));
    final entries = TrainingLog.instance.activitiesInRange(start, end);
    final metrics = SummaryMetrics.of(entries);
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final distance = metrics[ActivityMetric.distance];
    final timePoints = List.generate(30, (i) {
      final day = start.add(Duration(days: i));
      return entries
          .where((entry) => entry.day == day)
          .fold<int>(0, (sum, entry) => sum + entry.durationSec)
          .toDouble();
    });
    final distancePoints = List.generate(30, (i) {
      final day = start.add(Duration(days: i));
      return entries.where((entry) => entry.day == day).fold<double>(0, (sum, entry) {
            final value = SummaryMetrics.of([entry])[ActivityMetric.distance];
            return sum + (value?.toDouble() ?? 0);
          }) /
          1000;
    });
    final empty = entries.isEmpty;
    final first = switch (kind) {
      ProgressView.all => _tile(
          gc,
          label: t.timeCaps,
          value: clockLabel(seconds),
          chart: empty
              ? const SizedBox(height: 40)
              : Sparkline(
                  values: timePoints,
                  height: 40,
                  color: gc.textSecondary,
                  scale: fmt,
                ),
        ),
      ProgressView.strength => _tile(
          gc,
          label: t.tileVolume30,
          value: fit.volumeValue(fit.volume30dKg),
          unit: fit.volumeUnit,
          badge: change == null ? null : _delta(gc, change),
          chart: !fit.hasStrengthSessions
              ? const SizedBox(height: 40)
              : Sparkline(
                  values: [for (final v in fit.volumeChartPoints) fit.toDisplayWeight(v) / 1000],
                  height: 40,
                  color: gc.textSecondary,
                  scale: fmt,
                ),
        ),
      ProgressView.cardio => _tile(
          gc,
          label: t.runDistance,
          value: fit.distanceValue((distance ?? 0).toDouble() / 1000),
          unit: fit.distanceUnit,
          chart: empty
              ? const SizedBox(height: 40)
              : Sparkline(
                  values: distancePoints,
                  height: 40,
                  color: gc.textSecondary,
                  scale: fmt,
                ),
        ),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(
            child: weight == null
                ? _tile(gc,
                    label: t.weightLabel,
                    value: '—',
                    note: t.tileAddWeight,
                    onTap: () => _logBodyweight(context))
                : _tile(
                    gc,
                    label: t.weightLabel,
                    value: fit.weightValue(weight.kg),
                    unit: fit.units,
                    note: t.shortDate(weight.date),
                    chart: bw.length < 2
                        ? const SizedBox(height: 40)
                        : Sparkline(
                            values: [for (final v in bw) fit.toDisplayWeight(v)],
                            height: 40,
                            color: gc.textSecondary,
                            scale: fmt,
                          ),
                    onTap: () => showBodyweightSheet(context),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _consistency(BuildContext context, GymColors gc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(t.consistency.toUpperCase(),
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
              const Spacer(),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _showHeatToneSheet(context),
                child: Semantics(
                  button: true,
                  label: t.heatToneTitle,
                  child: Row(children: [
                    for (final c in heatRamp(gc, fit.heatTone).skip(1))
                      Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsetsDirectional.only(start: 3),
                        decoration:
                            BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
                      ),
                    const SizedBox(width: 7),
                    Icon(PhosphorIconsRegular.caretDown, size: 11, color: gc.textTertiary),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (fit.heatmapYear)
            HeatmapYear(
              levels: fit.heatmapShown,
              firstDay: fit.heatmapShownDate(0),
              weekdays: fit.heatmapLabels,
              onTapDay: (i) => _showDay(context, i),
            )
          else
            Heatmap(
              levels: fit.heatmapWeeks,
              firstDay: fit.heatmapWeekDate(0),
              labels: fit.heatmapLabels,
              onTapDay: (i) => _showDay(context, i),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Icon(PhosphorIconsFill.fire, size: 14, color: gc.accent),
            const SizedBox(width: 7),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(t.streakDays(fit.currentStreak),
                    maxLines: 1, style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.text)),
              ),
            ),
            const SizedBox(width: 12),
            const Spacer(),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(t.weekOfGoal(fit.daysDoneThisWeek, fit.weeklyTarget),
                    maxLines: 1, style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _sleep(GymColors gc) {
    if (!fit.healthShown.contains(HealthMetric.sleep)) return const SizedBox.shrink();
    double? average(int days) {
      final values = [for (final value in fit.healthSeries(HealthMetric.sleep, days)) ?value];
      if (values.isEmpty) return null;
      return values.reduce((a, b) => a + b) / values.length;
    }

    final week = average(7);
    final month = average(30);
    String hm(double minutes) =>
        '${minutes.round() ~/ 60}:${(minutes.round() % 60).toString().padLeft(2, '0')}';
    if (week == null && month == null) return const SizedBox.shrink();
    Widget stat(String label, double? value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(value == null ? '—' : hm(value),
                style: AppTheme.f(15, weight: FontWeight.w800, color: gc.text)),
            Text(label, style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary)),
          ]),
        );

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(children: [
        Icon(PhosphorIconsRegular.moonStars, size: 18, color: gc.info),
        const SizedBox(width: 10),
        Expanded(
          child: Text(t.healthSleep,
              style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text)),
        ),
        stat('7 ${t.unitDays}', week),
        const SizedBox(width: 16),
        stat('30 ${t.unitDays}', month),
      ]),
    );
  }

  Widget _totals(GymColors gc, ProgressView kind) {
    final all = TrainingLog.instance.activitiesInRange(
      DateTime(2000),
      DateTime.now().add(const Duration(days: 1)),
    );
    final entries = switch (kind) {
      ProgressView.strength => all.where((e) => e.kind == ActivityKind.strength),
      ProgressView.cardio => all.where((e) => e.kind == ActivityKind.cardio),
      ProgressView.all => all,
    };
    final metrics = SummaryMetrics.of(entries);
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final hours = seconds ~/ 3600;
    final timeValue = hours >= 1 ? groupedInt(hours) : '${seconds ~/ 60}';
    final timeUnit = hours >= 1 ? t.unitHours : 'min';
    final count = groupedInt((metrics[ActivityMetric.activityCount] ?? 0).toInt());
    if (kind == ProgressView.cardio) {
      final distance = metrics[ActivityMetric.distance];
      return Row(children: [
        Expanded(child: _tile(gc, label: t.allTimeSessions, value: count)),
        const SizedBox(width: 12),
        Expanded(child: _tile(gc, label: t.allTimeTime, value: timeValue, unit: timeUnit)),
        const SizedBox(width: 12),
        Expanded(
          child: _tile(
            gc,
            label: t.runDistance,
            value: distance == null ? '—' : fit.distanceValue(distance.toDouble() / 1000),
            unit: distance == null ? '' : fit.distanceUnit,
          ),
        ),
      ]);
    }
    final volume = metrics[ActivityMetric.volume];
    final lifted = volume == null ? ('—', '') : fit.liftedSpanOf(volume.toDouble());
    final cells = <(String, String, String)>[
      (t.allTimeSessions, count, ''),
      (t.allTimeSets, groupedInt((metrics[ActivityMetric.sets] ?? 0).toInt()), ''),
      (t.allTimeTime, timeValue, timeUnit),
      (t.allTimeLifted, lifted.$1, lifted.$2),
    ];
    Widget row(int from) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = from; i < from + 2; i++) ...[
                Expanded(child: _tile(gc, label: cells[i].$1, value: cells[i].$2, unit: cells[i].$3)),
                if (i == from) const SizedBox(width: 12),
              ],
            ],
          ),
        );
    return Column(children: [row(0), const SizedBox(height: 12), row(2)]);
  }

  Widget _thisWeek(GymColors gc) {
    final start = fit.weekStartDate;
    final sets = List<int>.filled(7, 0);
    for (final session in fit.sessions) {
      if (TrainingLog.instance.kindOfSession(session) != ActivityKind.strength) continue;
      final day = DateTime(session.day.year, session.day.month, session.day.day);
      final i = daysBetween(start, day);
      if (i >= 0 && i < 7) sets[i] += session.setCount;
    }
    final top = sets.fold(0, (m, v) => v > m ? v : m);
    final todayIndex = fit.todayIndex;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(t.thisWeekTitle.toUpperCase(),
                style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            const Spacer(),
            Text(t.setsThisWeek(sets.fold(0, (a, b) => a + b)),
                style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
          ]),
          const SizedBox(height: 18),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++) ...[
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(sets[i] > 0 ? '${sets[i]}' : '',
                            style: AppTheme.f(11,
                                weight: FontWeight.w700,
                                color: i == todayIndex ? gc.text : gc.textSecondary)),
                        const SizedBox(height: 6),
                        Container(
                          height: top == 0 ? 6 : (8 + 52 * sets[i] / top),
                          decoration: BoxDecoration(
                            color: sets[i] == 0
                                ? gc.bgRaised2
                                : (i == todayIndex ? gc.text : gc.text.withValues(alpha: 0.32)),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (i < 6) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                Expanded(
                  child: Text(
                    t.weekdayInitial(fit.weekdayAt(i)),
                    textAlign: TextAlign.center,
                    style: AppTheme.f(11,
                        weight: i == todayIndex ? FontWeight.w700 : FontWeight.w500,
                        color: i == todayIndex ? gc.text : gc.textTertiary),
                  ),
                ),
                if (i < 6) const SizedBox(width: 8),
              ],
            ],
          ),
          for (final (i, note) in fit.weekInsights.indexed) ...[
            SizedBox(height: i == 0 ? 18 : 10),
            _insight(gc, note),
          ],
        ],
      ),
    );
  }

  Widget _insight(GymColors gc, ({String kind, String text, String? exerciseId}) note) {
    final id = note.exerciseId;
    final row = Row(children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: gc.text.withValues(alpha: 0.07), shape: BoxShape.circle),
        child: Icon(
          switch (note.kind) {
            'load' => PhosphorIconsRegular.gauge,
            'muscle' => PhosphorIconsRegular.clockCounterClockwise,
            'balance' => PhosphorIconsRegular.scales,
            _ => PhosphorIconsRegular.trendUp,
          },
          size: 15,
          color: note.kind == 'up' ? gc.sage : gc.textSecondary,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(note.text,
            style: AppTheme.f(13, weight: FontWeight.w600, color: gc.text, height: 1.35)),
      ),
      if (id != null) ...[
        const SizedBox(width: 8),
        Icon(PhosphorIconsBold.caretRight, size: 12, color: gc.textTertiary),
      ],
    ]);
    if (id == null) return row;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => fit.openExercise(id), child: row);
  }

  List<({String label, bool done, String route})> _steps() => [
        (label: t.setupWorkout, done: TrainingLog.instance.activityDays.isNotEmpty, route: 'train'),
        (label: t.setupWeight, done: fit.bodyweight.isNotEmpty, route: 'weight'),
        (label: t.setupMeasures, done: fit.measures.isNotEmpty, route: 'measures'),
        (label: t.setupPhoto, done: fit.shotCount > 0, route: 'timeline'),
      ];

  List<String> get _missing =>
      [for (final s in _steps()) if (!s.done) s.label];

  void _goStep(BuildContext context, String route) {
    switch (route) {
      case 'train':
        fit.startWorkout();
      case 'weight':
        _logBodyweight(context);
      case 'measures':
        fit.goMeasures();
      case 'timeline':
        fit.goTimeline();
    }
  }

  Widget _setupCard(BuildContext context, GymColors gc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: gc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.setupTitle, style: AppTheme.f(15.5, color: gc.text)),
          const SizedBox(height: 4),
          Text(t.setupHint,
              style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.4)),
          const SizedBox(height: 14),
          for (final step in _steps())
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: step.done ? null : () => _goStep(context, step.route),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Row(children: [
                  Icon(
                    step.done ? PhosphorIconsFill.checkCircle : PhosphorIconsRegular.circleDashed,
                    size: 17,
                    color: step.done ? gc.sage : gc.textTertiary,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(step.label,
                        style: AppTheme.f(13,
                            weight: FontWeight.w500,
                            color: step.done ? gc.textTertiary : gc.text)),
                  ),
                  if (!step.done)
                    Icon(PhosphorIconsBold.caretRight, size: 13, color: gc.textTertiary),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _blocks(
    BuildContext context,
    GymColors gc,
    List<double> bw,
    List<({String name, int pct})> split,
    List<PersonalRecord> prs,
    ProgressView kind,
  ) {
    return [
      if (kind != ProgressView.cardio) ...[
        if (fit.hasStrengthSessions) _thisWeek(gc),
        if (fit.trackedExercises.isNotEmpty) StrengthCard(),
        if (fit.structuralBalance != null) const BalanceCard(),
        if (prs.isNotEmpty) PrCard(prs),
      ],
      if (kind != ProgressView.strength && (fit.hasRunningGoal || fit.hasProgrammeRunGoal))
        const RunGoalCard(compact: true),
      if (kind != ProgressView.strength) const CardioProgressCard(),
      if (fit.trainingLoad.present || fit.injuryActive) TrainingLoadCard(),
      if (fit.readinessRecent.rated > 0) ReadinessCard(),
      if (fit.shotCount > 0) _timelineCard(gc),
      if (fit.measures.isNotEmpty) _measuresCard(gc),
      if (fit.healthShown.isNotEmpty) const HealthCard(),
    ];
  }

  Widget _timelineCard(GymColors gc) {
    final pair = fit.comparePair;
    final last = fit.lastEntry;
    final left = fit.daysUntilPhoto;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: fit.goTimeline,
      child: SoftCard(
        radius: 22,
        borderColor: Colors.transparent,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: gc.accentSoft, shape: BoxShape.circle),
                  child: Icon(PhosphorIconsBold.clockCounterClockwise, size: 16, color: gc.accent),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.timeline,
                          style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                      if (last != null && left != null) ...[
                        const SizedBox(height: 3),
                        Text(fit.photoDue ? t.photoDueNow : t.photoNextIn(left),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.s(11.5,
                                weight: FontWeight.w600,
                                color: fit.photoDue ? gc.accent : gc.textTertiary)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
              ],
            ),
            const SizedBox(height: 16),
            if (last == null)
              Text(t.timelineHint, style: AppTheme.s(13, color: gc.textSecondary, height: 1.5))
            else if (pair == null)
              Row(
                children: [
                  SizedBox(width: 66, child: _shotThumb(gc, last)),
                  const SizedBox(width: 12),
                  Expanded(child: _track(gc, [last.date], last.date, last.date, null)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 66,
                    child: AspectRatio(
                      aspectRatio: 0.78,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: gc.border, width: 1.4),
                        ),
                        child: Icon(PhosphorIconsRegular.plus, size: 16, color: gc.textTertiary),
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  SizedBox(width: 66, child: _shotThumb(gc, pair.from)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _track(
                      gc,
                      [for (final e in fit.timelineAsc) e.date],
                      pair.from.date,
                      pair.to.date,
                      t.daysApart(fit.compareDays),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(width: 66, child: _shotThumb(gc, pair.to)),
                ],
              ),
            if (last != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 66,
                    child: Text(t.shortDate((pair?.from ?? last).date),
                        textAlign: TextAlign.center,
                        style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
                  ),
                  Expanded(
                    child: pair == null
                        ? Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(t.compareNeedTwo,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.s(11, weight: FontWeight.w500, color: gc.textTertiary)),
                            const SizedBox(height: 4),
                            _hideShotsBtn(gc),
                          ])
                        : _hideShotsBtn(gc),
                  ),
                  SizedBox(
                    width: 66,
                    child: pair == null
                        ? null
                        : Text(t.shortDate(pair.to.date),
                            textAlign: TextAlign.center,
                            style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _track(GymColors gc, List<DateTime> dates, DateTime from, DateTime to, String? label) {
    final span = to.difference(from).inMinutes.abs();
    final spots = [
      for (final d in dates)
        if (!d.isBefore(from) && !d.isAfter(to)) span == 0 ? 0.0 : d.difference(from).inMinutes / span,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.d(13.5, weight: FontWeight.w700, color: gc.text)),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: 14,
          child: CustomPaint(
            size: const Size(double.infinity, 14),
            painter: _TrackPainter(spots, gc.accent, gc.border, gc.bgRaised, open: label == null),
          ),
        ),
      ],
    );
  }

  Widget _hideShotsBtn(GymColors gc) {
    final hidden = fit.hideShots;
    return Semantics(
      button: true,
      toggled: hidden,
      label: hidden ? t.showPhotos : t.hidePhotos,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          fit.toggleHideShots();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(hidden ? PhosphorIconsRegular.eyeSlash : PhosphorIconsRegular.eye,
                  size: 15, color: hidden ? gc.accent : gc.textTertiary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(t.photoCount(fit.shotCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.s(11, weight: FontWeight.w500, color: gc.textTertiary)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shotThumb(GymColors gc, ProgressEntry entry) {
    final name = entry.media.isEmpty ? null : entry.media.first;
    final path = name == null ? null : MediaStore.pathFor(name);
    return AspectRatio(
      aspectRatio: 0.78,
      child: Container(
        decoration: BoxDecoration(
          color: gc.bgRaised2,
          borderRadius: BorderRadius.circular(12),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: gc.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: path == null
            ? Icon(PhosphorIconsRegular.imageSquare, size: 16, color: gc.textTertiary)
            : TweenAnimationBuilder<double>(
                tween: Tween(end: fit.hideShots ? 1 : 0),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      left: -28 * v,
                      top: -28 * v,
                      right: -28 * v,
                      bottom: -28 * v,
                      child: ImageFiltered(
                        enabled: v > 0.01,
                        imageFilter: ui.ImageFilter.blur(sigmaX: 14 * v, sigmaY: 14 * v, tileMode: TileMode.mirror),
                        child: Transform.scale(
                          scale: 1 + 0.8 * v,
                          child: FileThumb(path,
                              errorBuilder: (_, _, _) =>
                                  Icon(PhosphorIconsRegular.imageSquare, size: 16, color: gc.textTertiary)),
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: v,
                      child: ColoredBox(
                        color: gc.bgRaised2.withValues(alpha: 0.35),
                        child: Icon(PhosphorIconsRegular.eyeSlash, size: 18, color: gc.text),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _measuresCard(GymColors gc) {
    final tracked = fit.trackedMeasures;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: fit.goMeasures,
      child: SoftCard(
        radius: 22,
        borderColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(t.measures.toUpperCase(),
                      style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                ),
                Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
              ],
            ),
            const SizedBox(height: 12),
            if (tracked.isEmpty)
              Text(t.measuresHint, style: AppTheme.s(13, color: gc.textSecondary, height: 1.5))
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final key in tracked.take(6)) _measureChip(gc, key),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _measureChip(GymColors gc, String key) {
    final latest = fit.latestMeasure(key)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: gc.bgRaised2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fit.measureTitle(key),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.s(10.5, weight: FontWeight.w600, color: gc.textTertiary)),
          const SizedBox(height: 3),
          Text(fit.measureLabel(key, latest.value),
              style: AppTheme.d(15, weight: FontWeight.w700, color: gc.text)),
        ],
      ),
    );
  }

  void _showDay(BuildContext context, int index) => showDaySheet(context, fit.heatmapShownDate(index));

  void _logBodyweight(BuildContext context) => showLogBodyweightSheet(context);
}

void _showHeatToneSheet(BuildContext context) {
  showAppSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _HeatToneSheet(),
  );
}

class _HeatToneSheet extends StatefulWidget {
  const _HeatToneSheet();

  @override
  State<_HeatToneSheet> createState() => _HeatToneSheetState();
}

class _HeatToneSheetState extends State<_HeatToneSheet> {
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: sheetPad(context),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(t.heatToneTitle, style: AppTheme.f(19, color: gc.text)),
          const SizedBox(height: 8),
          Text(t.heatToneHint,
              textAlign: TextAlign.center,
              style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary)),
          const SizedBox(height: 20),
          for (final tone in kHeatTones)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => fit.setHeatTone(tone)),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: gc.bgRaised2,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: fit.heatTone == tone ? gc.text : Colors.transparent, width: 1.4),
                ),
                child: Row(children: [
                  for (final c in heatRamp(gc, tone))
                    Container(
                      width: 20,
                      height: 20,
                      margin: const EdgeInsetsDirectional.only(end: 6),
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(t.heatToneName(tone),
                        style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                  ),
                  if (fit.heatTone == tone) Icon(PhosphorIconsBold.check, size: 16, color: gc.text),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.spots, this.color, this.rail, this.bg, {this.open = false});
  final List<double> spots;
  final Color color;
  final Color rail;
  final Color bg;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = rail
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    if (open) {
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), line);
      }
      canvas.drawCircle(Offset(5, y), 5, Paint()..color = color);
      return;
    }
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    const inset = 5.0;
    final w = size.width - inset * 2;
    canvas.drawLine(
      Offset(inset, y),
      Offset(inset + w, y),
      Paint()
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0.25), color])
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    for (final s in spots) {
      final c = Offset(inset + w * s, y);
      final edge = s <= 0.001 || s >= 0.999;
      canvas.drawCircle(c, edge ? 5 : 3.5, Paint()..color = bg);
      canvas.drawCircle(
          c,
          edge ? 5 : 3.5,
          Paint()
            ..color = edge ? color : color.withValues(alpha: 0.7)
            ..style = edge ? PaintingStyle.fill : PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter o) =>
      o.spots != spots || o.color != color || o.rail != rail || o.open != open;
}

