import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';

/// The per-exercise opt-out of adaptive progression: what the engine may move,
/// and what stays at the reps and load the routine prescribes.
Future<void> showAdaptiveSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => const AdaptiveOptOutSheet(),
);

class AdaptiveOptOutSheet extends StatefulWidget {
  const AdaptiveOptOutSheet({super.key});

  @override
  State<AdaptiveOptOutSheet> createState() => _AdaptiveOptOutSheetState();
}

class _AdaptiveOptOutSheetState extends State<AdaptiveOptOutSheet> {
  void _tap(String exerciseId) {
    HapticFeedback.selectionClick();
    setState(() => fit.toggleAdaptiveOptOut(exerciseId));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final ids = fit.adaptiveCandidates;
    return Container(
      padding: sheetPad(context),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(PhosphorIconsRegular.trendUp, size: 17, color: gc.sage),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.adaptiveOptOutTitle,
                  style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.adaptiveOptOutHint,
            style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
          ),
          if (fit.trainsDistance) ...[
            const SizedBox(height: 14),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                if (fit.hasProgrammeRunGoal) return;
                final target = fit.weeklyRunTargetKm;
                final text = await askText(
                  context,
                  title: t.runGoalSet,
                  initial: target == null ? '20' : target.toStringAsFixed(1),
                );
                final km = double.tryParse((text ?? '').replaceAll(',', '.'));
                if (km != null) fit.setWeeklyRunTarget(km);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  Icon(PhosphorIconsRegular.personSimpleRun, size: 18, color: gc.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      fit.hasProgrammeRunGoal
                          ? '${t.programmeWeek(fit.activeProgrammeRunWeekNumber() ?? 1)} · ${fit.activeProgrammeRunTargetKm()!.toStringAsFixed(1)} ${t.runKm}'
                          : fit.weeklyRunTargetKm == null
                              ? t.runGoalSet
                              : '${t.runGoalTitle} · ${fit.weeklyRunTargetKm!.toStringAsFixed(1)} km',
                      style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                    ),
                  ),
                  Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (ids.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                t.adaptiveOptOutEmpty,
                style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final id in ids)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tap(id),
                        child: SizedBox(
                          height: 48,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  t.catalogName(id, fit.exerciseById(id)!.name),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text),
                                ),
                              ),
                              const SizedBox(width: 12),
                              TinySwitch(on: !fit.adaptiveOptOut.contains(id)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          PrimaryButton(label: t.done, onTap: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
