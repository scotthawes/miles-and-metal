import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';
import '../programmes/programme_model.dart';
import 'programme_slot_card.dart';

/// Active programme sessions scheduled for today, shown on Home alongside the
/// ad-hoc and weekly-plan actions.
class ProgrammeTodayCard extends StatelessWidget {
  const ProgrammeTodayCard({super.key, this.now});

  /// Test hook for a fixed day; production uses [DateTime.now].
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: fit,
      builder: (context, _) {
        final today = now ?? DateTime.now();
        final current = fit.activeProgrammeForDay(today);
        if (current == null || current.programme.id == myWeeklyPlanProgrammeId) {
          return const SizedBox.shrink();
        }
        final gc = context.gc;
        final programme = current.programme;
        final week = programme.weeks[current.weekIndex];
        final slots = week.slotsOn(today.weekday);
        final meta = [
          t.programmeWeek(current.weekIndex + 1),
          if (week.phase.trim().isNotEmpty) week.phase.trim(),
        ].join(' · ');
        final target = fit.programmeWeekTargetKm(programme, current.weekIndex);
        final nextTarget = fit.programmeWeekTargetKm(programme, current.weekIndex + 1);
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.programmeTodayTitle.toUpperCase(),
                            style: AppTheme.f(10.5,
                                weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                        const SizedBox(height: 3),
                        Text(programme.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
                        const SizedBox(height: 2),
                        Text(meta, style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoundAction(
                    key: const ValueKey('programme-today-open'),
                    label: t.programmesTitle,
                    size: 34,
                    onTap: () => fit.pushRoute('programmes'),
                    child: Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.text),
                  ),
                ],
              ),
              if (target != null) ...[
                const SizedBox(height: 10),
                _runTarget(gc, target, fit.activeProgrammeRunDoneKm(now: today), nextTarget),
              ],
              const SizedBox(height: 12),
              if (slots.isEmpty)
                Text(t.restDayShort,
                    style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary))
              else
                for (var i = 0; i < slots.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  ProgrammeSlotCard(
                    programme: programme,
                    weekIndex: current.weekIndex,
                    weekday: today.weekday,
                    slotIndex: i,
                    slot: slots[i],
                  ),
                ],
            ],
          ),
        );
      },
    );
  }

  Widget _runTarget(GymColors gc, double target, double done, double? next) {
    final pct = target <= 0 ? 0.0 : (done / target).clamp(0.0, 1.0);
    final nextText = next != null && (next - target).abs() > 0.05
        ? t.runGoalNext(next.toStringAsFixed(1))
        : null;
    return Container(
      key: const ValueKey('programme-run-target'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(PhosphorIconsRegular.personSimpleRun, size: 14, color: gc.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${done.toStringAsFixed(1)} / ${target.toStringAsFixed(1)} ${t.runKm}',
                key: const ValueKey('programme-run-target-text'),
                style: AppTheme.f(13, weight: FontWeight.w800, color: gc.text),
              ),
            ),
            if (nextText != null)
              Text(nextText,
                  style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textSecondary)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: gc.bgRaised,
              valueColor: AlwaysStoppedAnimation<Color>(gc.accent),
            ),
          ),
        ],
      ),
    );
  }
}
