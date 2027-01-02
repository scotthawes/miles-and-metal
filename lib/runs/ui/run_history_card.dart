import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../model/run_session.dart';
import '../store/run_store.dart';
import 'run_start_sheet.dart' show runTypeName;

class RunHistoryCard extends StatelessWidget {
  const RunHistoryCard({super.key, required this.run});

  final RunSummary run;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final day = run.start.toLocal();
    final clock = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(day),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final meta = [
      clock,
      clockLabel(run.movingSec),
      if (run.avgHr != null) '\u2665 ${run.avgHr}',
      if (run.avgCadence != null)
        '${run.avgCadence} ${run.sport == RunSport.ride ? t.runCadenceRpm : t.runCadenceSpm}',
    ].join(' · ');
    return Pressable(
      scale: 0.98,
      onTap: () {
        fit.activeRunId = run.id;
        fit.pushRoute('run-detail');
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(t.weekdayShort(day.weekday).toUpperCase(),
                  style: AppTheme.f(9, weight: FontWeight.w800, color: gc.accent, letterSpacing: 0.8)),
              Text('${day.day}',
                  style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text, height: 1.15)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(
                  run.sport == RunSport.ride
                      ? PhosphorIconsRegular.bicycle
                      : PhosphorIconsRegular.personSimpleRun,
                  size: 15,
                  color: gc.accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    run.name.isEmpty ? runTypeName(run.type) : run.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text),
                  ),
                ),
              ]),
              const SizedBox(height: 2),
              Text(meta, style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary)),
              const SizedBox(height: 6),
              Text(
                '${(run.distanceM / 1000).toStringAsFixed(2)} ${t.runKm} · ${runTypeName(run.type)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textTertiary),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
