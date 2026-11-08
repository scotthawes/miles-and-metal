
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';import '../l10n/l10n.dart';
import '../log/activity_entry.dart';
import '../log/training_log.dart';
import '../models/workout.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/check_in.dart';
import '../widgets/charts.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_notch.dart';
import '../runs/model/run_session.dart';
import '../runs/ui/run_start_sheet.dart' show runTypeName;
import '../widgets/nutrition_art.dart' show ValueLineChart;
import '../widgets/rolling_text.dart';
import '../widgets/ruler_picker.dart';
import '../widgets/timer_panel.dart' show clockLabel;
import '../widgets/set_kind.dart';
import '../widgets/ui_kit.dart';
import 'session_photos.dart';
import 'start_sheet.dart';

void showLogBodyweightSheet(BuildContext context) {
  final start = fit.latestBodyweight?.kg ?? fit.profile.weightKg;
  showAppSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _LogBodyweightSheet(start: start),
  );
}

void showBodyweightSheet(BuildContext context) => showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _BodyweightSheet(),
    );

class _BodyweightSheet extends StatefulWidget {
  const _BodyweightSheet();

  @override
  State<_BodyweightSheet> createState() => _BodyweightSheetState();
}

class _BodyweightSheetState extends State<_BodyweightSheet> {
  int _days = 90;

  Future<void> _editGoal() async {
    final goal = fit.weightGoalKg;
    final v = await askNumber(
      context,
      title: t.weightGoalTitle(fit.units),
      initial: goal > 0 ? fit.weightValue(goal) : '',
      decimal: true,
    );
    if (v == null) return;
    fit.setWeightGoal(v <= 0 ? 0 : fit.fromDisplayWeight(v));
  }

  String _signed(double kg) => '${kg > 0 ? '+' : kg < 0 ? '−' : ''}${fit.weightLabel(kg.abs())}';

  String _pct(double v) => '${v > 0 ? '+' : v < 0 ? '−' : ''}${decimalText(v.abs().toStringAsFixed(2))} %';

  Future<void> _pickAim() async {
    final gc = context.gc;
    await showAppSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheet) => Container(
        padding: sheetPad(sheet),
        decoration: sheetDecoration(gc),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          SheetTitle(t.paceAimTitle, subtitle: t.paceAimHint),
          const SizedBox(height: 14),
          OptionGroup([
            for (final (aim, label, detail) in [
              ('lose', t.paceLose, t.paceLoseRange),
              ('hold', t.paceHold, t.paceHoldRange),
              ('gain', t.paceGain, t.paceGainRange),
              ('', t.paceAuto, t.paceAutoHint),
            ])
              OptionItem(label,
                  detail: detail,
                  selected: fit.weightAim == aim,
                  onTap: () {
                    fit.setWeightAim(aim);
                    Navigator.pop(sheet);
                  }),
          ]),
        ]),
      ),
    );
  }

  Widget _paceCard(GymColors gc) {
    final pace = fit.weightPace!;
    final status = fit.weightPaceStatus;
    final aim = fit.effectiveWeightAim;
    final band = NutritionState.paceCorridors[aim];
    final (text, color) = switch (status) {
      'onPace' => (t.paceOn, gc.sage),
      'tooFast' => (t.paceTooFast, gc.warn),
      'tooSlow' => (t.paceTooSlow, gc.brass),
      'wrongWay' => (t.paceWrongWay, gc.danger),
      'drifting' => (t.paceDrifting, gc.warn),
      _ => (t.paceSetAim, gc.textSecondary),
    };
    const span = 1.5;
    double at(double v) => ((v + span) / (span * 2)).clamp(0.0, 1.0);
    return Pressable(
      scale: 0.98,
      onTap: _pickAim,
      child: SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${_signed(pace.kgPerWeek)}/${t.weekShort}',
                style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(_pct(pace.pctPerWeek),
                  style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.textSecondary)),
            ),
            const Spacer(),
            Icon(PhosphorIconsRegular.slidersHorizontal, size: 16, color: gc.textTertiary),
          ]),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            return SizedBox(
              height: 16,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 5,
                  height: 6,
                  child: DecoratedBox(
                      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(3))),
                ),
                if (band != null)
                  Positioned(
                    left: w * at(band.$1),
                    width: w * (at(band.$2) - at(band.$1)),
                    top: 5,
                    height: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: gc.sage.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                Positioned(
                  left: w / 2 - 0.75,
                  top: 2,
                  width: 1.5,
                  height: 12,
                  child: ColoredBox(color: gc.textTertiary.withValues(alpha: 0.5)),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: at(pace.pctPerWeek)),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Positioned(
                    left: (w * v - 8).clamp(0.0, w - 16),
                    top: 0,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: gc.bgRaised, width: 3),
                      ),
                    ),
                  ),
                ),
              ]),
            );
          }),
          const SizedBox(height: 12),
          Row(children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text)),
            ),
            Text(
                switch (aim) {
                  'lose' => t.paceLose,
                  'gain' => t.paceGain,
                  'hold' => t.paceHold,
                  _ => '',
                },
                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textTertiary)),
          ]),
          const SizedBox(height: 4),
          Text(t.paceBasis, style: AppTheme.s(11.5, color: gc.textTertiary)),
        ]),
      ),
    );
  }

  List<(DateTime, double)> _weeks(List<BodyweightEntry> all) {
    final sums = <DateTime, (double, int)>{};
    for (final e in all) {
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      final start = shiftDays(d, -((d.weekday - fit.weekStartDay + 7) % 7));
      final (sum, n) = sums[start] ?? (0.0, 0);
      sums[start] = (sum + e.kg, n + 1);
    }
    final keys = sums.keys.toList()..sort();
    return [for (final k in keys) (k, sums[k]!.$1 / sums[k]!.$2)];
  }

  Widget _kicker(GymColors gc, String text) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 22, bottom: 10),
        child: Text(text.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
      );

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: fit,
      builder: (context, _) {
        final all = [...fit.bodyweight]..sort((a, b) => a.date.compareTo(b.date));
        final trend = fit.bodyweightTrend;
        final from = _days == 0 ? null : shiftDays(DateTime.now(), -_days);
        bool inRange(BodyweightEntry e) => from == null || !e.date.isBefore(from);
        final shown = all.where(inRange).toList();
        final trendShown = trend.where(inRange).toList();
        final latest = fit.latestBodyweight;
        final kg = latest?.kg ?? 0.0;
        final goal = fit.weightGoalKg;
        final diff = goal > 0 && kg > 0 ? goal - kg : 0.0;
        final weeks = _weeks(all);
        final recentWeeks = weeks.length > 8 ? weeks.sublist(weeks.length - 8) : weeks;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
          decoration: sheetDecoration(gc),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 16),
                SheetTitle(t.bodyweightLabel, subtitle: latest == null ? null : t.shortDateYear(latest.date)),
                const SizedBox(height: 14),
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      RollingText(kg > 0 ? decimalText(fit.weightValue(kg)) : '—',
                          style: AppTheme.f(46, weight: FontWeight.w800, color: gc.text, height: 1.1)),
                      const SizedBox(width: 6),
                      Text(fit.units, style: AppTheme.f(17, weight: FontWeight.w700, color: gc.textSecondary)),
                    ],
                  ),
                ),
                if (trendShown.length >= 2) ...[
                  const SizedBox(height: 4),
                  Text(
                    t.weightChangeRange(_signed(trendShown.last.kg - trendShown.first.kg)),
                    textAlign: TextAlign.center,
                    style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.textSecondary),
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: SegToggle([
                    SegOption(t.days30, _days == 30, () => setState(() => _days = 30)),
                    SegOption(t.days90, _days == 90, () => setState(() => _days = 90)),
                    SegOption(t.days365, _days == 365, () => setState(() => _days = 365)),
                    SegOption(t.daysAll, _days == 0, () => setState(() => _days = 0)),
                  ]),
                ),
                const SizedBox(height: 16),
                if (shown.length >= 2)
                  TrendChart(
                    values: [for (final e in shown) fit.toDisplayWeight(e.kg)],
                    height: 130,
                    color: gc.info,
                    scale: fmt,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text(t.trackWeight,
                        textAlign: TextAlign.center, style: AppTheme.s(13, color: gc.textSecondary)),
                  ),
                const SizedBox(height: 16),
                ToolGroup([
                  ToolRow(
                    label: t.weightGoalLabel,
                    control: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _editGoal,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(goal > 0 ? fit.weightLabel(goal) : '—',
                            style: AppTheme.f(14, weight: FontWeight.w800, color: gc.accent)),
                        const SizedBox(width: 6),
                        Icon(PhosphorIconsBold.pencilSimple, size: 13, color: gc.accent),
                      ]),
                    ),
                  ),
                ]),
                if (goal > 0 && kg > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    diff.abs() < 0.05
                        ? t.weightGoalReached
                        : diff < 0
                            ? t.weightToLose(fit.weightLabel(-diff))
                            : t.weightToGain(fit.weightLabel(diff)),
                    textAlign: TextAlign.center,
                    style: AppTheme.f(12.5, weight: FontWeight.w700, color: diff.abs() < 0.05 ? gc.sage : gc.textSecondary),
                  ),
                ],
                if (fit.weightPace != null) ...[
                  _kicker(gc, t.paceTitle),
                  _paceCard(gc),
                ],
                if (recentWeeks.length >= 2) ...[
                  _kicker(gc, t.weeklyAvgTitle),
                  SoftCard(
                    radius: 22,
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                    child: ValueLineChart(
                      values: [for (final w in recentWeeks) fit.toDisplayWeight(w.$2)],
                      labels: [for (final w in recentWeeks) t.shortDate(w.$1)],
                      format: (v) => fmt((v * 10).round() / 10),
                      color: gc.info,
                      goal: goal > 0 ? fit.toDisplayWeight(goal) : null,
                      fromZero: false,
                      height: 150,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftCard(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(children: [
                      for (var i = recentWeeks.length - 1; i >= 0; i--)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            Expanded(
                              child: Text(t.weekOfDate(t.shortDate(recentWeeks[i].$1)),
                                  style: AppTheme.s(12.5, color: gc.textSecondary)),
                            ),
                            Text(fit.weightLabel(recentWeeks[i].$2),
                                style: AppTheme.f(13.5, weight: FontWeight.w800, color: gc.text)),
                            SizedBox(
                              width: 74,
                              child: i == 0
                                  ? const SizedBox.shrink()
                                  : Text(
                                      _signed(recentWeeks[i].$2 - recentWeeks[i - 1].$2),
                                      textAlign: TextAlign.right,
                                      style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textTertiary),
                                    ),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                ],
                if (all.isNotEmpty) ...[
                  _kicker(gc, t.bodyweightHistory),
                  SoftCard(
                    radius: 22,
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(children: [
                      for (final e in all.reversed.take(30))
                        Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.shortDateYear(e.date), style: AppTheme.s(12.5, color: gc.textSecondary)),
                                if (e.note.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2, bottom: 6, right: 8),
                                    child: Text(e.note,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.3)),
                                  ),
                              ],
                            ),
                          ),
                          Text(fit.weightLabel(e.kg), style: AppTheme.f(13.5, weight: FontWeight.w700, color: gc.text)),
                          Semantics(
                            button: true,
                            label: '${t.delete} ${fit.weightLabel(e.kg)}',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => fit.deleteBodyweight(e),
                              child: SizedBox(
                                width: 46,
                                height: 42,
                                child: Icon(PhosphorIconsRegular.trash, size: 14, color: gc.textTertiary),
                              ),
                            ),
                          ),
                        ]),
                    ]),
                  ),
                ],
                const SizedBox(height: 18),
                PrimaryButton(label: sentenceCase(t.logBodyweight), onTap: () => showLogBodyweightSheet(context)),
              ],
            ),
          ),
        );
      },
    );
  }
}

void showDaySheet(BuildContext context, DateTime date) => showAppSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _DaySheet(date: date),
    );

class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(animation: fit, builder: (context, _) => _body(context));
  }

  Widget _body(BuildContext context) {
    final gc = context.gc;
    final s = fit.daySummary(date);
    return Container(
      decoration: sheetDecoration(gc),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: sheetPad(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 18),
            Text(t.longDate(date),
                style: AppTheme.d(20, weight: FontWeight.w700, color: gc.text)),
            _DayRuns(date: date),
            const SizedBox(height: 14),
            if (s == null) ...[
              if (TrainingLog.instance.activitiesOn(date).isEmpty)
                Text(t.restDay, style: AppTheme.s(14, color: gc.textSecondary)),
            ] else ...[
              Row(children: [
                Expanded(child: _stat(gc, t.exercisesCaps, '${s.exercises}')),
                const SizedBox(width: 10),
                Expanded(child: _stat(gc, t.setsCaps, '${s.sets}')),
                const SizedBox(width: 10),
                Expanded(child: _stat(gc, t.volume, fit.volumeLabel(s.volume))),
                if (s.durationSec > 0) ...[
                  const SizedBox(width: 10),
                  Expanded(child: _stat(gc, t.timeCaps, '${s.durationSec ~/ 60}m')),
                ],
              ]),
              const SizedBox(height: 16),
              Text(t.tapToEdit, style: AppTheme.s(11, color: gc.textTertiary)),
              const SizedBox(height: 10),
              for (final logged in fit.sessionsOn(date)) ...[
                _sessionHeader(context, gc, logged),
                for (final ex in [...logged.exercises]) _loggedRow(context, gc, logged, ex),
                const SizedBox(height: 6),
              ],
            ],
            if (!fit.isSessionActive && !_isFuture) ...[
              const SizedBox(height: 14),
              GhostButton(
                label: t.logWorkoutAction,
                icon: PhosphorIconsRegular.plus,
                onTap: () {
                  Navigator.of(context).pop();
                  showStartSheet(context, day: date);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool get _isFuture {
    final now = DateTime.now();
    return date.isAfter(DateTime(now.year, now.month, now.day, 23, 59));
  }

  Widget _sessionHeader(BuildContext context, GymColors gc, LoggedSession s) {
    final title = fit.sessionTitle(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: t.sessionName,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _renameSession(context, s),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(
                  child: Row(children: [
                    Flexible(
                      child: Text(
                        title ?? t.nameWorkout,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: title == null
                            ? AppTheme.f(13, weight: FontWeight.w600, color: gc.textTertiary)
                            : AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(PhosphorIconsRegular.pencilSimple, size: 13, color: gc.textTertiary),
                  ]),
                ),
                if (fit.askCheckIn || s.sleep != null || s.energy != null) ...[
                  const SizedBox(width: 8),
                  _checkInPill(context, gc, s),
                ],
              ]),
            ),
          ),
        ),
        _sessionMeta(context, gc, s),
        if (fit.momentsOf(s).isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: SessionPhotos(s, framed: false),
          ),
      ],
    );
  }

  void _showCheckIn(BuildContext context, LoggedSession s) => showAppSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) {
          final gc = sheetCtx.gc;
          return Container(
            decoration: sheetDecoration(gc),
            padding: sheetPad(sheetCtx),
            child: AnimatedBuilder(
              animation: fit,
              builder: (_, _) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SheetHandle(),
                const SizedBox(height: 18),
                CheckInCard(s, flat: true),
                const SizedBox(height: 8),
              ]),
            ),
          );
        },
      );

  Widget _checkInPill(BuildContext context, GymColors gc, LoggedSession s) {
    Widget part(IconData icon, int? v, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: v == null ? gc.textTertiary : color),
          const SizedBox(width: 4),
          Text(v == null ? '–' : '$v', style: AppTheme.s(11, weight: FontWeight.w700, color: gc.textSecondary)),
        ]);
    return Semantics(
      button: true,
      label: t.checkInTitle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showCheckIn(context, s),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            part(PhosphorIconsRegular.moon, s.sleep, gc.sage),
            const SizedBox(width: 8),
            part(PhosphorIconsRegular.lightning, s.energy, gc.brass),
          ]),
        ),
      ),
    );
  }

  Future<void> _renameSession(BuildContext context, LoggedSession s) async {
    final current = fit.sessionTitle(s) ?? '';
    final name = await askText(context, title: t.sessionName, initial: current, hint: t.sessionNameHint);
    if (name != null && name != current) fit.renameSession(s, name);
  }

  Widget _sessionMeta(BuildContext context, GymColors gc, LoggedSession s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Row(children: [
              Flexible(
                child: Text(
                  '${t.setCount(s.setCount)} · ${fit.volumeLabel(s.volume)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary, letterSpacing: 1),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: t.editDuration,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _editDuration(context, s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: gc.bgRaised2,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(PhosphorIconsRegular.timer, size: 12, color: gc.textSecondary),
                      const SizedBox(width: 5),
                      Text(s.durationSec > 0 ? '${(s.durationSec / 60).round()} min' : '– min',
                          style: AppTheme.s(11, weight: FontWeight.w700, color: gc.textSecondary)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          Semantics(
            button: true,
            label: t.copyWorkout,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Clipboard.setData(ClipboardData(text: fit.workoutText(s)));
                showNotchToast(context, t.copiedDone, icon: PhosphorIconsRegular.copy, accent: gc.accent);
              },
              child: SizedBox(
                width: 40,
                height: 36,
                child: Icon(PhosphorIconsRegular.copy, size: 16, color: gc.textTertiary),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: t.deleteWorkout,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _confirmDeleteWorkout(context, s),
              child: SizedBox(
                width: 40,
                height: 36,
                child: Icon(PhosphorIconsRegular.trash, size: 16, color: gc.textTertiary),
              ),
            ),
          ),
          if (!fit.isSessionActive)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _confirmResume(context, s),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: gc.emberSoft,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(PhosphorIconsFill.play, size: 11, color: gc.ember),
                  const SizedBox(width: 6),
                  Text(t.continueWorkout,
                      style: AppTheme.d(11, weight: FontWeight.w700, color: gc.ember, letterSpacing: 1)),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editDuration(BuildContext context, LoggedSession s) async {
    final v = await askRuler(
      context,
      title: t.editDuration,
      value: s.durationSec > 0 ? (s.durationSec / 60).roundToDouble() : 60,
      min: 1,
      max: 300,
      step: 1,
      unit: 'min',
    );
    if (v != null) fit.setSessionDuration(s, v.round() * 60);
  }

  Future<void> _confirmDeleteWorkout(BuildContext context, LoggedSession s) async {
    final ok = await askConfirm(
      context,
      title: t.deleteWorkout,
      body: t.deleteWorkoutBody,
      confirmLabel: t.delete,
      danger: true,
    );
    if (!ok) return;
    fit.deleteSession(s);
    if (context.mounted && fit.sessionsOn(date).isEmpty) Navigator.of(context).pop();
  }

  Future<void> _confirmResume(BuildContext context, LoggedSession s) async {
    final ok = await askConfirm(
      context,
      title: t.continueWorkout,
      body: t.continueWorkoutBody,
      confirmLabel: t.continueWorkout,
    );
    if (!ok || !context.mounted) return;
    Navigator.of(context).pop();
    fit.resumeLoggedSession(s);
  }

  Widget _loggedRow(BuildContext context, GymColors gc, LoggedSession s, LoggedExercise e) {
    final detail = fit.setsSummary(e.sets);
    final kcal = fit.cardioKcal(s, e);
    final records = fit.recordSets;
    final broke = [for (final st in e.workingSets) if (records.contains(st)) st];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: gc.accent, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.catalogName(e.id, e.name), style: AppTheme.s(13, weight: FontWeight.w600, color: gc.text)),
                const SizedBox(height: 2),
                Text(detail, style: AppTheme.s(11, color: gc.textSecondary)),
                if (broke.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    RecordBadge(label: sentenceCase(t.personalRecord), size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(broke.map(fit.loggedSetLabel).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.s(11, weight: FontWeight.w700, color: gc.brass)),
                    ),
                  ]),
                ],
                if (kcal != null) ...[
                  const SizedBox(height: 2),
                  Text('${kcal.own ? '' : '≈ '}${fit.energyOf(kcal.active)} ${fit.energyUnit} ${t.kcalActive}',
                      style: AppTheme.s(11, weight: FontWeight.w600, color: gc.warn)),
                ],
                for (var i = 0; i < e.sets.length; i++)
                  if (e.sets[i].note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(PhosphorIconsFill.notePencil, size: 11, color: gc.textTertiary),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(t.setNoteLine(i + 1, e.sets[i].note),
                            style: AppTheme.s(11, color: gc.textSecondary, height: 1.3)),
                      ),
                    ]),
                  ],
              ],
            ),
          ),
          Semantics(
            button: true,
            label: '${t.editEntry} ${t.catalogName(e.id, e.name)}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showEditLoggedSheet(context, s, e),
              child: SizedBox(
                width: 40,
                height: 44,
                child: Icon(PhosphorIconsRegular.pencilSimple, size: 16, color: gc.textTertiary),
              ),
            ),
          ),
          if (s.exercises.length > 1)
          Semantics(
            button: true,
            label: '${t.deleteCaps} ${t.catalogName(e.id, e.name)}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _confirmDelete(context, s, e),
              child: SizedBox(
                width: 40,
                height: 44,
                child: Icon(PhosphorIconsRegular.trash, size: 16, color: gc.textTertiary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, LoggedSession s, LoggedExercise e) async {
    final ok = await askConfirm(
      context,
      title: t.deleteEntry,
      body: t.deleteEntryBody(t.catalogName(e.id, e.name)),
      confirmLabel: t.delete,
    );
    if (ok) fit.deleteLoggedExercise(s, e);
  }

  Widget _stat(GymColors gc, String label, String value) {
    Widget fit1(Widget child) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child);
    return SoftCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          fit1(Text(label,
              maxLines: 1,
              softWrap: false,
              style: AppTheme.s(9, weight: FontWeight.w600, color: gc.textSecondary, letterSpacing: 1))),
          const SizedBox(height: 4),
          fit1(Text(value,
              maxLines: 1, softWrap: false, style: AppTheme.d(17, weight: FontWeight.w700, color: gc.text))),
        ],
      ),
    );
  }
}

class _LogBodyweightSheet extends StatefulWidget {
  const _LogBodyweightSheet({required this.start});
  final double start;
  @override
  State<_LogBodyweightSheet> createState() => _LogBodyweightSheetState();
}

class _LogBodyweightSheetState extends State<_LogBodyweightSheet> {
  late double _shown = ((fit.toDisplayWeight(widget.start)) * 10).round() / 10;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.paddingOf(context).bottom),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 18),
          Text(t.logBodyweight,
              style: AppTheme.d(14, weight: FontWeight.w600, color: gc.text, letterSpacing: 2)),
          const SizedBox(height: 4),
          Text(t.trackWeight, style: AppTheme.s(13, color: gc.textSecondary)),
          const SizedBox(height: 18),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RollingText(decimalText(_shown.toStringAsFixed(1)),
                  style: AppTheme.f(52, weight: FontWeight.w800, color: gc.text, height: 1.1)),
              const SizedBox(width: 6),
              Text(fit.units, style: AppTheme.f(18, weight: FontWeight.w700, color: gc.textSecondary)),
            ],
          ),
          const SizedBox(height: 16),
          RulerPicker(
            value: _shown,
            min: fit.isLb ? 60 : 25,
            max: fit.isLb ? 660 : 300,
            step: 0.1,
            majorEvery: 10,
            label: (v) => '${v.round()}',
            onChanged: (v) => setState(() => _shown = v),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(PhosphorIconsRegular.notePencil, size: 16, color: gc.textTertiary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _note,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: gc.accent,
                  style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    hintText: t.bodyweightNoteHint,
                    hintStyle: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textTertiary),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: t.save,
            onTap: () {
              fit.addBodyweight(fit.fromDisplayWeight(_shown), note: _note.text);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

}

void showEditLoggedSheet(BuildContext context, LoggedSession s, LoggedExercise e) {
  final gc = context.gc;
  showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => AnimatedBuilder(
      animation: fit,
      builder: (sheetCtx, _) {
        if (!s.exercises.contains(e)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
          });
        }
        final repsOnly = fit.isRepsOnly(e.id);
        return Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
          decoration: sheetDecoration(gc),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SheetHandle(),
                  const SizedBox(height: 18),
                  Text(t.catalogName(e.id, e.name), style: AppTheme.d(20, weight: FontWeight.w700, color: gc.text)),
                  const SizedBox(height: 4),
                  Text(t.editEntryHint, style: AppTheme.s(12, color: gc.textSecondary)),
                  const SizedBox(height: 16),
                  for (int i = 0; i < e.sets.length; i++) ...[
                    _editSetRow(gc, s, e, i, repsOnly),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 4),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => fit.addLoggedSet(e),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border.all(color: gc.border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(t.addSet,
                          style: AppTheme.s(13,
                              weight: FontWeight.w600, color: gc.textSecondary, letterSpacing: 1)),
                    ),
                  ),
                  if (fit.loggedDistance(e) && fit.walksOrRuns(e)) ...[
                    const SizedBox(height: 12),
                    _cardioKcalCard(sheetCtx, gc, s, e),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(label: t.done, onTap: () => Navigator.pop(sheetCtx), height: 52),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _cardioKcalCard(BuildContext context, GymColors gc, LoggedSession s, LoggedExercise e) {
  final kcal = fit.cardioKcal(s, e);
  final incline = e.incline ?? 0;
  Widget link(String label, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(label, style: AppTheme.s(13, weight: FontWeight.w600, color: gc.accent)),
        ),
      );
  return Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(PhosphorIconsFill.fire, size: 18, color: gc.warn),
            const SizedBox(width: 8),
            if (kcal == null)
              Expanded(child: Text(t.kcalNeedsData, style: AppTheme.s(13, color: gc.textSecondary)))
            else ...[
              Text('${kcal.own ? '' : '≈ '}${fit.energyOf(kcal.active)} ${fit.energyUnit}',
                  style: AppTheme.d(20, weight: FontWeight.w700, color: gc.text)),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${t.kcalActive} · ${kcal.own ? t.kcalYours : t.kcalEstimated}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.s(12, color: gc.textSecondary)),
              ),
            ],
          ],
        ),
        if (kcal != null) ...[
          const SizedBox(height: 4),
          Text(t.kcalTotalRest('${fit.energyOf(kcal.total)} ${fit.energyUnit}'),
              style: AppTheme.s(11.5, color: gc.textTertiary)),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(t.inclineLabel, style: AppTheme.s(13, weight: FontWeight.w500, color: gc.text))),
            StepperControl(
              value: '${fmt(incline)} %',
              onDec: () => fit.setLoggedIncline(e, incline - 0.5),
              onInc: () => fit.setLoggedIncline(e, incline + 0.5),
              onEdit: () async {
                final v = await askNumber(context, title: t.inclineLabel, initial: fmt(incline), decimal: true);
                if (v != null) fit.setLoggedIncline(e, v);
              },
              minWidth: 52,
              btnSize: 26,
              gap: 8,
              fontSize: 14,
            ),
          ],
        ),
        if (kcal != null && !kcal.own) ...[
          const SizedBox(height: 6),
          Text(t.kcalHowEstimated, style: AppTheme.s(11, color: gc.textTertiary, height: 1.35)),
        ],
        Row(
          children: [
            link(t.kcalUseOwn, () async {
              final v = await askNumber(context,
                  title: t.kcalOwnTitle, initial: kcal == null ? '' : '${fit.energyOf(kcal.active)}', decimal: false);
              if (v != null) fit.setLoggedKcal(e, fit.kcalFromShown(v).round());
            }),
            if (e.kcal != null) ...[
              const SizedBox(width: 18),
              link(t.kcalBackToEstimate, () => fit.setLoggedKcal(e, null)),
            ],
          ],
        ),
      ],
    ),
  );
}

Widget _editSetRow(GymColors gc, LoggedSession s, LoggedExercise e, int i, bool repsOnly) {
  final set = e.sets[i];
  final distance = fit.loggedDistance(e);
  final timed = !distance && fit.loggedTimed(e);
  Widget cell(String label, String value, VoidCallback onDec, VoidCallback onInc, {double minWidth = 30}) => Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: AppTheme.s(9.5, weight: FontWeight.w600, color: gc.textTertiary, letterSpacing: 1)),
            ),
            const SizedBox(height: 2),
            StepperControl(
              value: value,
              onDec: onDec,
              onInc: onInc,
              minWidth: minWidth,
              btnSize: 26,
              gap: 8,
              fontSize: 14,
            ),
          ],
        ),
      );
  final time = cell(t.timeCol, durationLabel(set.sec ?? 0), () => fit.bumpLoggedSec(e, i, -1),
      () => fit.bumpLoggedSec(e, i, 1),
      minWidth: 40);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: Text('${i + 1}', style: AppTheme.d(15, weight: FontWeight.w700, color: gc.text)),
        ),
        if (distance) ...[
          cell(t.distanceCol(fit.distanceUnit).replaceAll(RegExp(r'\s*\(.*\)'), ''), fit.distanceValue(set.km ?? 0),
              () => fit.bumpLoggedKm(e, i, -1), () => fit.bumpLoggedKm(e, i, 1),
              minWidth: 36),
          time,
        ] else ...[
          if (timed)
            time
          else
            cell(t.repsCol, '${set.reps}', () => fit.bumpLoggedReps(e, i, -1), () => fit.bumpLoggedReps(e, i, 1)),
          if (!repsOnly && (!timed || set.weight > 0))
            cell(t.weightCol(fit.units.toUpperCase()), fit.weightValue(set.weight), () => fit.bumpLoggedWeight(e, i, -1),
                () => fit.bumpLoggedWeight(e, i, 1),
                minWidth: 34),
        ],
        Semantics(
          button: true,
          label: t.removeSet,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => fit.removeLoggedSet(s, e, i),
            child: SizedBox(
              width: 36,
              height: 40,
              child: Icon(PhosphorIconsRegular.x, size: 14, color: gc.textTertiary),
            ),
          ),
        ),
      ],
    ),
  );
}

class _DayRuns extends StatelessWidget {
  const _DayRuns({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: Listenable.merge([fit, TrainingLog.instance]),
      builder: (context, _) {
        final runs = TrainingLog.instance
            .activitiesOn(date)
            .whereType<CardioEntry>()
            .map((entry) => entry.run)
            .toList();
        if (runs.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 14),
            Text(t.runsTitle.toUpperCase(),
                style: AppTheme.s(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            const SizedBox(height: 8),
            for (final run in runs)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  fit.activeRunId = run.id;
                  Navigator.of(context).pop();
                  fit.pushRoute('run-detail');
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Icon(
                      run.sport == RunSport.ride
                          ? PhosphorIconsRegular.bicycle
                          : PhosphorIconsRegular.personSimpleRun,
                      size: 16,
                      color: gc.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        run.name.isEmpty ? runTypeName(run.type) : run.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.s(14, weight: FontWeight.w600, color: gc.text),
                      ),
                    ),
                    Text(
                      '${(run.distanceM / 1000).toStringAsFixed(2)} ${t.runKm} · ${clockLabel(run.movingSec)}',
                      style: AppTheme.s(12.5, weight: FontWeight.w600, color: gc.textSecondary),
                    ),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }
}
