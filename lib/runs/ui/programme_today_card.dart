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
        final gc = context.gc;
        final current = fit.activeProgrammeForDay(today);
        final active = fit.activeProgramme;
        final programme = (current != null && current.programme.id != myWeeklyPlanProgrammeId)
            ? current.programme
            : (active != null && active.id != myWeeklyPlanProgrammeId ? active : null);
        if (programme == null) {
          // A weekly-plan-only user already has a plan; the no-programmes
          // copy would be wrong for them.
          if (fit.myWeeklyPlan != null) return const SizedBox.shrink();
          return _signupCta(gc);
        }

        final started = current != null;
        final weekIndex = current?.weekIndex ?? 0;
        final week = programme.weeks.isEmpty ? null : programme.weeks[weekIndex.clamp(0, programme.weeks.length - 1)];
        final slots = started && week != null ? week.slotsOn(today.weekday) : const <ProgrammeSlot>[];
        final meta = [
          if (programme.weeks.isNotEmpty) t.programmeWeekOf(weekIndex + 1, programme.weeks.length),
          if (week != null && week.phase.trim().isNotEmpty) week.phase.trim(),
          if (programme.goal.trim().isNotEmpty) programme.goal.trim(),
        ].join(' · ');
        final target = started ? fit.programmeWeekTargetKm(programme, weekIndex) : null;
        final nextTarget = started ? fit.programmeWeekTargetKm(programme, weekIndex + 1) : null;
        final nextSessions = _nextSessions(programme, today, started: started);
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
                        if (!started && programme.startDate != null)
                          Text(t.programmeStartDate(t.longDate(programme.startDate!)),
                              style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
                        if (programme.eventDate != null)
                          Text(_eventText(programme.eventDate!), style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary)),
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
              if (!started)
                const SizedBox.shrink()
              else if (slots.isEmpty)
                Text(t.restDayShort,
                    style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary))
              else
                for (var i = 0; i < slots.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  ProgrammeSlotCard(
                    programme: programme,
                    weekIndex: weekIndex,
                    weekday: today.weekday,
                    slotIndex: i,
                    slot: slots[i],
                  ),
                ],
              if (nextSessions.isNotEmpty) ...[
                const SizedBox(height: 12),
                _nextSessionsList(gc, nextSessions),
              ],
            ],
          ),
        );
      },
    );
  }

  /// No active programme: Today still needs a visible path into programmes
  /// (catalogue → wizard), instead of the card silently disappearing.
  Widget _signupCta(GymColors gc) => GestureDetector(
        key: const ValueKey('programme-signup-cta'),
        behavior: HitTestBehavior.opaque,
        onTap: () => fit.pushRoute('programmes'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
          child: Row(
            children: [
              Icon(PhosphorIconsRegular.calendarBlank, size: 22, color: gc.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.programmeTodayTitle.toUpperCase(),
                        style: AppTheme.f(10.5,
                            weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                    const SizedBox(height: 3),
                    Text(t.programmeEmpty,
                        style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final goal in [
                          t.programmeDistance5k,
                          t.programmeDistance10k,
                          t.programmeDistanceHalf,
                          t.programmeDistanceMarathon,
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: gc.bgRaised2,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(goal,
                                style: AppTheme.f(11, weight: FontWeight.w700, color: gc.text)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(PhosphorIconsRegular.caretRight, size: 18, color: gc.text),
            ],
          ),
        ),
      );

  String _eventText(DateTime eventDate) {
    final today = now ?? DateTime.now();
    final days = daysBetween(DateTime(today.year, today.month, today.day), eventDate);
    if (days < 0) return t.programmeEventPassed;
    return '${t.programmeEventOn(t.longDate(eventDate))} · ${t.programmeEventCountdown((days / 7).ceil())}';
  }

  /// The next three dated slot-days after today (or from the start date for
  /// a programme that has not begun), derived from the plan itself.
  List<({DateTime day, List<ProgrammeSlot> slots})> _nextSessions(Programme programme, DateTime today,
      {required bool started}) {
    if (programme.weeks.isEmpty) return const [];
    final start = programme.startDate;
    final anchor = started
        ? DateTime(today.year, today.month, today.day + 1)
        : (start == null ? DateTime(today.year, today.month, today.day) : DateTime(start.year, start.month, start.day));
    final out = <({DateTime day, List<ProgrammeSlot> slots})>[];
    for (var offset = 0; offset < 70 && out.length < 3; offset++) {
      final day = DateTime(anchor.year, anchor.month, anchor.day + offset);
      final weekIndex = start == null ? 0 : daysBetween(start, day) ~/ 7;
      if (weekIndex < 0 || weekIndex >= programme.weeks.length) {
        if (start != null && weekIndex >= programme.weeks.length) break;
        continue;
      }
      final slots = programme.weeks[weekIndex].slotsOn(day.weekday);
      if (slots.isNotEmpty) out.add((day: day, slots: slots));
    }
    return out;
  }

  Widget _nextSessionsList(GymColors gc, List<({DateTime day, List<ProgrammeSlot> slots})> sessions) {
    return Column(
      key: const ValueKey('programme-next-sessions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sessions.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(
            key: ValueKey('programme-next-$i'),
            children: [
              Icon(PhosphorIconsRegular.calendarBlank, size: 13, color: gc.textTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${t.shortDate(sessions[i].day)} · ${_slotTitle(sessions[i].slots.first)}'
                  '${sessions[i].slots.length > 1 ? ' +${sessions[i].slots.length - 1}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _slotTitle(ProgrammeSlot slot) {
    if (slot.isRun) {
      final template = fit.intervalTemplateById(slot.runSessionId ?? '');
      return template?.name ?? slot.label.trim();
    }
    final routine = fit.routineById(slot.routineId ?? '');
    return routine != null ? fit.routineTitle(routine) : slot.label.trim();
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
