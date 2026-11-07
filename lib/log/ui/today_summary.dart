import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../runs/ui/run_screen.dart' show paceText;
import '../../runs/ui/run_start_sheet.dart' show runTypeName, showRunStartSheet;
import '../../screens/start_sheet.dart' show showStartSheet;
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/svg_icon.dart' show Ic;
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../activity_entry.dart';
import '../metrics.dart';

class TodaySummaryCard extends StatelessWidget {
  const TodaySummaryCard({super.key, required this.entries});

  final List<ActivityEntry> entries;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final hasLift = entries.any((entry) => entry.kind == ActivityKind.strength);
    final hasRun = entries.any((entry) => entry.kind == ActivityKind.cardio);
    return Container(
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.today,
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 12),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _Entry(entry: entries[i]),
          ],
          const SizedBox(height: 16),
          if (hasLift && !hasRun)
            Row(children: [
              Expanded(
                child: PrimaryButton(
                  label: t.runStartTitle,
                  height: 48,
                  onTap: () => showRunStartSheet(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: t.trainAgain,
                  height: 48,
                  bg: gc.bgRaised2,
                  fg: gc.text,
                  onTap: () => showStartSheet(context),
                ),
              ),
            ])
          else if (hasRun && !hasLift)
            Row(children: [
              Expanded(
                child: PrimaryButton(
                  label: t.startWorkout,
                  icon: Ic.play,
                  height: 48,
                  onTap: () => showStartSheet(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: t.runStartTitle,
                  height: 48,
                  bg: gc.bgRaised2,
                  fg: gc.text,
                  onTap: () => showRunStartSheet(context),
                ),
              ),
            ])
          else
            Row(children: [
              Expanded(
                child: PrimaryButton(
                  label: t.startWorkout,
                  icon: Ic.play,
                  height: 48,
                  bg: gc.bgRaised2,
                  fg: gc.text,
                  onTap: () => showStartSheet(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: t.runStartTitle,
                  height: 48,
                  bg: gc.bgRaised2,
                  fg: gc.text,
                  onTap: () => showRunStartSheet(context),
                ),
              ),
            ]),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.entry});

  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final metrics = SummaryMetrics.of([entry]);
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final isLift = entry.kind == ActivityKind.strength;
    final name = switch (entry) {
      StrengthEntry(:final session) => fit.sessionHeading(session),
      CardioEntry(:final run) => run.name.isEmpty ? runTypeName(run.type) : run.name,
    };
    final clock = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(entry.start),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final distance = metrics[ActivityMetric.distance];
    final pace = distance == null || distance == 0 || seconds == 0
        ? null
        : seconds / (distance.toDouble() / 1000);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Icon(
            isLift ? PhosphorIconsRegular.barbell : PhosphorIconsRegular.personSimpleRun,
            size: 16,
            color: isLift ? gc.brass : gc.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
          ),
          const SizedBox(width: 8),
          Text(clock, style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textTertiary)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (isLift) ...[
            _cell(gc, t.timeCaps, clockLabel(seconds)),
            const SizedBox(width: 8),
            _cell(gc, t.setsCaps, '${(metrics[ActivityMetric.sets] ?? 0).toInt()}'),
            const SizedBox(width: 8),
            _cell(
              gc,
              t.volume,
              metrics[ActivityMetric.volume] == null
                  ? '—'
                  : fit.volumeLabel(metrics[ActivityMetric.volume]!.toDouble()),
            ),
          ] else ...[
            _cell(gc, t.runMoving, clockLabel(seconds)),
            const SizedBox(width: 8),
            _cell(
              gc,
              t.runDistance,
              distance == null ? '—' : fit.distanceLabel(distance.toDouble() / 1000),
            ),
            const SizedBox(width: 8),
            _cell(gc, t.runPace, paceText(pace)),
          ],
        ]),
      ],
    );
  }

  Widget _cell(GymColors gc, String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
          decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitText(label,
                  style: AppTheme.f(8.5,
                      weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 0.9)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text)),
              ),
            ],
          ),
        ),
      );
}
