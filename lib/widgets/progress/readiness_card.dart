import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../check_in.dart';
import '../ui_kit.dart';

class ReadinessCard extends StatelessWidget {
  const ReadinessCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final effect = fit.readinessEffect;
    final recent = fit.readinessRecent;
    final String headline;
    if (effect == null) {
      headline = t.readinessWaiting;
    } else if (effect.pct.abs() < 3) {
      headline = effect.sleep ? t.readinessSleepNone : t.readinessEnergyNone;
    } else if (effect.pct < 0) {
      headline = effect.sleep ? t.readinessSleepLess(-effect.pct) : t.readinessEnergyLess(-effect.pct);
    } else {
      headline = effect.sleep ? t.readinessSleepMore(effect.pct) : t.readinessEnergyMore(effect.pct);
    }
    Widget avg(IconData icon, String label, double? v, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(icon, size: 15, color: v == null ? gc.textTertiary : color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary)),
              ),
              Text(v == null ? '–' : checkInWord(v.round()),
                  style: AppTheme.f(12.5, weight: FontWeight.w700, color: v == null ? gc.textTertiary : gc.text)),
            ]),
          ),
        );
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.readinessTitle.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 8),
        Text(headline, style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text, height: 1.3)),
        const SizedBox(height: 4),
        Text(effect == null ? t.readinessWaitingHint : t.readinessHint,
            style: AppTheme.s(12.5, color: gc.textSecondary, height: 1.4)),
        const SizedBox(height: 14),
        Text(t.readinessLast30, style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
        const SizedBox(height: 8),
        Row(children: [
          avg(PhosphorIconsRegular.moon, t.checkInSleep, recent.sleep, gc.sage),
          const SizedBox(width: 8),
          avg(PhosphorIconsRegular.lightning, t.checkInEnergy, recent.energy, gc.brass),
        ]),
      ]),
    );
  }
}

