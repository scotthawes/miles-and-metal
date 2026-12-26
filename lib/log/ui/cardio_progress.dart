import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../runs/ui/run_screen.dart' show paceText;
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/charts.dart' show Sparkline;
import '../../widgets/ui_kit.dart';
import '../activity_entry.dart';
import '../metrics.dart';
import '../training_log.dart';

class CardioProgressCard extends StatelessWidget {
  const CardioProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day + 1);
    final start = end.subtract(const Duration(days: 30));
    final entries = TrainingLog.instance
        .activitiesInRange(start, end)
        .where((entry) => entry.kind == ActivityKind.cardio)
        .toList();
    final metrics = SummaryMetrics.of(entries);
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final distance = metrics[ActivityMetric.distance];
    final heart = metrics[ActivityMetric.averageHeartRate];
    final pace = distance == null || distance == 0 || seconds == 0
        ? null
        : seconds / (distance.toDouble() / 1000);
    final points = [
      for (final entry in entries.reversed)
        ((SummaryMetrics.of([entry])[ActivityMetric.distance] ?? 0).toDouble()) / 1000,
    ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => fit.pushRoute('runs'),
      child: SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.runsTitle.toUpperCase(),
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 12),
          Row(children: [
            _stat(gc, '${entries.length}', t.runsTitle),
            _stat(gc,
                distance == null ? '—' : fit.distanceLabel(distance.toDouble() / 1000),
                t.runDistance),
            _stat(gc, paceText(pace), t.runPace),
          ]),
          if (heart != null) ...[
            const SizedBox(height: 6),
            Text('${t.hrTitle} · ${heart.round()}',
                style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
          ],
          if (points.length >= 2) ...[
            const SizedBox(height: 12),
            Sparkline(values: points, height: 56, color: gc.accent, scale: fmt),
          ],
        ],
      ),
      ),
    );
  }

  Widget _stat(GymColors gc, String value, String label) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: AppTheme.f(20, weight: FontWeight.w800, color: gc.text, height: 1.1)),
            ),
            const SizedBox(height: 3),
            FitText(label,
                style: AppTheme.f(9,
                    weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 0.9)),
          ],
        ),
      );
}
