import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../charts.dart' show Sparkline;
import '../ui_kit.dart';

class TrainingLoadCard extends StatelessWidget {
  const TrainingLoadCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final load = fit.trainingLoad;
    final latest = load.latest;
    final injury = fit.injury;
    final scale = injury?.scaleOn(DateTime.now()) ?? 1;
    final headline = load.spiked
        ? t.trainingLoadSpike
        : load.stale
        ? t.trainingLoadStale
        : null;
    Widget stat(String label, double value) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
        child: Column(
          children: [
            Text(
              '${value.round()}',
              style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
            ),
            const SizedBox(height: 2),
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.f(9, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 0.9),
            ),
          ],
        ),
      ),
    );
    final points = [
      for (final day in load.days.skip(load.days.length > 60 ? load.days.length - 60 : 0)) day.ctl,
    ];
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.trainingLoadTitle.toUpperCase(),
                  style: AppTheme.f(
                    10.5,
                    weight: FontWeight.w700,
                    color: gc.textTertiary,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              Text(
                '${t.trainingLoadWeek} · ${load.weeklyLoad.round()}',
                style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textSecondary),
              ),
            ],
          ),
          if (headline != null) ...[
            const SizedBox(height: 10),
            Text(
              headline,
              style: AppTheme.f(14, weight: FontWeight.w700, color: gc.warn, height: 1.3),
            ),
          ],
          if (latest != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                stat(t.trainingLoadFitness, latest.ctl),
                const SizedBox(width: 8),
                stat(t.trainingLoadFatigue, latest.atl),
                const SizedBox(width: 8),
                stat(t.trainingLoadForm, latest.tsb),
              ],
            ),
          ],
          if (points.length >= 2) ...[
            const SizedBox(height: 12),
            Sparkline(values: points, height: 48, color: gc.accent, scale: (v) => '${v.round()}'),
          ],
          const SizedBox(height: 10),
          Text(t.trainingLoadHint, style: AppTheme.s(12, color: gc.textSecondary, height: 1.4)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(PhosphorIconsRegular.bandaids, size: 15, color: scale < 1 ? gc.warn : gc.textTertiary),
              const SizedBox(width: 8),
              if (scale < 1)
                Expanded(
                  child: Text(
                    t.injuryActive((scale * 100).round()),
                    style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary),
                  ),
                )
              else
                const Spacer(),
              TextButton(
                onPressed: scale < 1 ? fit.clearInjury : fit.flagInjury,
                child: Text(scale < 1 ? t.injuryClear : t.injuryFlag),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
