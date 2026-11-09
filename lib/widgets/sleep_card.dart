import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class SleepCard extends StatelessWidget {
  const SleepCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!fit.sleepAvailable) return const SizedBox.shrink();
    final night = fit.sleepLastNight;
    if (night == null) return const SizedBox.shrink();
    final gc = context.gc;
    final wake = night.wake;
    final bed = wake?.subtract(Duration(minutes: night.minutes));
    String at(DateTime time) => MaterialLocalizations.of(context).formatTimeOfDay(
          TimeOfDay.fromDateTime(time),
          alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
        );
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(children: [
        Icon(PhosphorIconsRegular.moonStars, size: 18, color: gc.info),
        const SizedBox(width: 10),
        Expanded(
          child: Text(t.healthSleep, style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text)),
        ),
        if (bed != null && wake != null) ...[
          Text('${at(bed)} – ${at(wake)}',
              style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textTertiary)),
          const SizedBox(width: 12),
        ],
        Text('${night.minutes ~/ 60}:${(night.minutes % 60).toString().padLeft(2, '0')}',
            style: AppTheme.f(17, weight: FontWeight.w800, color: gc.text)),
      ]),
    );
  }
}
