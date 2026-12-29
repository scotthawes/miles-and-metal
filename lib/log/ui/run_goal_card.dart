import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';

class RunGoalCard extends StatelessWidget {
  const RunGoalCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final programmeTarget = fit.activeProgrammeRunTargetKm();
    final useProgramme = programmeTarget != null;
    if (!useProgramme && !fit.hasRunningGoal) return const SizedBox.shrink();
    final block = fit.runningBlock;
    if (!useProgramme && (block == null || fit.weeklyRunTargetKm == null || fit.weeklyRunNextKm == null)) {
      return const SizedBox.shrink();
    }
    final target = useProgramme ? programmeTarget : fit.weeklyRunTargetKm!;
    final next = useProgramme
        ? (fit.activeProgrammeRunNextKm() ?? programmeTarget)
        : fit.weeklyRunNextKm!;
    final done = useProgramme ? fit.activeProgrammeRunDoneKm() : fit.weeklyRunDoneKm;
    final weekLabel = useProgramme
        ? t.programmeWeek(fit.activeProgrammeRunWeekNumber() ?? 1)
        : t.runGoalWeek('${block!.week}');
    final pct = target <= 0 ? 0.0 : (done / target).clamp(0.0, 1.0);
    String km(double v) => v.toStringAsFixed(1);
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 14 : 18, compact ? 12 : 16, compact ? 14 : 18, compact ? 12 : 16),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(PhosphorIconsRegular.personSimpleRun, size: 15, color: gc.accent),
            const SizedBox(width: 7),
            Expanded(
              child: Text(t.runGoalTitle.toUpperCase(),
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            ),
            Text(weekLabel,
                style: AppTheme.f(11, weight: FontWeight.w700, color: gc.textSecondary)),
          ]),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text('${km(done)} / ${km(target)} ${t.runKm}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(compact ? 17 : 20, weight: FontWeight.w800, color: gc.text, height: 1.1)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(t.runGoalNext(km(next)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: gc.bgRaised2,
              valueColor: AlwaysStoppedAnimation<Color>(gc.accent),
            ),
          ),
        ],
      ),
    );
  }
}
