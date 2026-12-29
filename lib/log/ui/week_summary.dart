import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts.dart' show GoalRing;
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../activity_entry.dart';
import '../metrics.dart';
import '../training_log.dart';

class WeekSummaryCard extends StatelessWidget {
  const WeekSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final entries = TrainingLog.instance.activitiesInWeek(
      DateTime.now(),
      weekStartDay: fit.weekStartDay,
    );
    final metrics = SummaryMetrics.of(entries);
    final activities = (metrics[ActivityMetric.activityCount] ?? 0).toInt();
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final distance = metrics[ActivityMetric.distance];
    final volume = metrics[ActivityMetric.volume];
    final liftSeconds = entries
        .where((entry) => entry.kind == ActivityKind.strength)
        .fold<int>(0, (sum, entry) => sum + entry.durationSec);
    final runSeconds = seconds - liftSeconds;
    final lifts = entries.where((entry) => entry.kind == ActivityKind.strength).length;
    final runs = entries.length - lifts;
    final lifted = volume == null ? null : fit.volumeLabel(volume.toDouble());
    final covered = distance == null ? null : fit.distanceLabel(distance.toDouble() / 1000);

    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(t.thisWeek,
                style: AppTheme.f(10.5,
                    weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            const Spacer(),
            Column(children: [
              GoalRing(pct: fit.goalPct.toDouble(), size: 42),
              const SizedBox(height: 5),
              Text(t.goalDaysShort(fit.daysDoneThisWeek, fit.weeklyTarget),
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textSecondary)),
            ]),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            _tile(gc, t.statWorkouts, '$activities'),
            const SizedBox(width: 8),
            _tile(gc, t.timeCaps, seconds == 0 ? '—' : clockLabel(seconds)),
            const SizedBox(width: 8),
            _tile(gc, t.runDistance, covered ?? '—'),
            const SizedBox(width: 8),
            _tile(gc, t.volume, lifted ?? '—'),
          ]),
          if (seconds > 0) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: SizedBox(
                height: 8,
                child: Row(children: [
                  if (liftSeconds > 0)
                    Expanded(flex: liftSeconds, child: ColoredBox(color: gc.brass)),
                  if (runSeconds > 0)
                    Expanded(flex: runSeconds, child: ColoredBox(color: gc.accent)),
                ]),
              ),
            ),
            const SizedBox(height: 7),
            Row(children: [
              Text('$lifts · ${clockLabel(liftSeconds)}',
                  style: AppTheme.f(10, weight: FontWeight.w700, color: gc.brass)),
              const Spacer(),
              Text('$runs · ${clockLabel(runSeconds)}',
                  style: AppTheme.f(10, weight: FontWeight.w700, color: gc.accent)),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _tile(GymColors gc, String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FitText(label,
                style: AppTheme.f(8.5,
                    weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 0.9)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text, height: 1.1)),
            ),
          ],
        ),
      );
}
