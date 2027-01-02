import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../log/training_log.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/sheet_page.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../model/run_session.dart';
import '../store/run_store.dart';
import 'run_start_sheet.dart' show runTypeName;

class RunListScreen extends StatefulWidget {
  const RunListScreen({super.key, this.seed});

  final List<RunSummary>? seed;

  @override
  State<RunListScreen> createState() => _RunListScreenState();
}

class _RunListScreenState extends State<RunListScreen> {
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: Listenable.merge([fit, TrainingLog.instance]),
      builder: (context, _) {
        final runs = widget.seed ?? TrainingLog.instance.runs;
        return RiseScope(
          id: 'runs',
          once: false,
          child: SheetPage(
            title: t.runsTitle,
            eyebrow: t.history,
            onBack: fit.popRoute,
            children: [
              _shoesRow(gc),
              const SizedBox(height: 10),
              if (runs.isEmpty)
                _empty(gc)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < runs.length; i++) ...[
                      Rise(index: i, child: _row(gc, runs[i])),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(GymColors gc, RunSummary summary) {
    final shoe = fit.shoeById(summary.shoeId);
    return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          fit.activeRunId = summary.id;
          fit.pushRoute('run-detail');
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            Icon(
              summary.sport == RunSport.ride
                  ? PhosphorIconsRegular.bicycle
                  : PhosphorIconsRegular.personSimpleRun,
              size: 20,
              color: gc.accent,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    summary.name.isEmpty ? runTypeName(summary.type) : summary.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${t.longDate(summary.start.toLocal())} · ${(summary.distanceM / 1000).toStringAsFixed(2)} ${t.runKm}${shoe == null ? '' : ' · ${shoe.name}'}',
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(clockLabel(summary.movingSec),
                style: AppTheme.f(15, weight: FontWeight.w700, color: gc.textSecondary)),
          ]),
        ),
      );
  }

  Widget _shoesRow(GymColors gc) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: fit.goShoes,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            Icon(PhosphorIconsRegular.sneaker, size: 20, color: gc.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t.shoesTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
            ),
            const SizedBox(width: 10),
            Icon(PhosphorIconsRegular.caretRight, size: 16, color: gc.textTertiary),
          ]),
        ),
      );

  Widget _empty(GymColors gc) => Container(
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
        child: Column(children: [
          Icon(PhosphorIconsRegular.personSimpleRun, size: 30, color: gc.textTertiary),
          const SizedBox(height: 12),
          Text(t.runsEmpty,
              textAlign: TextAlign.center,
              style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
        ]),
      );
}
