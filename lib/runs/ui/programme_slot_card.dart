import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';
import '../intervals/interval_names.dart';
import '../programmes/programme_model.dart';
import 'run_start_sheet.dart';

/// One scheduled programme slot (a run session or a strength routine) with its
/// completion state and start/mark-done/undo actions.
class ProgrammeSlotCard extends StatelessWidget {
  const ProgrammeSlotCard({
    super.key,
    required this.programme,
    required this.weekIndex,
    required this.weekday,
    required this.slotIndex,
    required this.slot,
  });

  final Programme programme;
  final int weekIndex;
  final int weekday;
  final int slotIndex;
  final ProgrammeSlot slot;

  ProgrammeSlotRef get _ref => ProgrammeSlotRef(
        programmeId: programme.id,
        weekIndex: weekIndex,
        weekday: weekday,
        slotIndex: slotIndex,
      );

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final template = slot.isRun ? fit.intervalTemplateById(slot.runSessionId!) : null;
    final routine = slot.isStrength ? fit.routineById(slot.routineId!) : null;
    final missing = fit.isProgrammeSlotMissing(slot);
    final done = fit.isProgrammeSlotDone(programme.id, weekIndex, weekday, slotIndex);
    final key = programmeSlotKey(programme.id, weekIndex, weekday, slotIndex);
    final rawRef = slot.isRun ? slot.runSessionId : slot.routineId;
    final label = slot.label.trim();
    var title = slot.isRun
        ? (template?.name ?? (label.isNotEmpty ? label : rawRef ?? ''))
        : (routine != null
            ? fit.routineTitle(routine)
            : (label.isNotEmpty ? label : rawRef ?? ''));
    if (title.trim().isEmpty) title = t.programmeMissing;

    final details = <String>[];
    if (missing) {
      details.add([t.programmeMissing, if ((rawRef ?? '').trim().isNotEmpty) rawRef!.trim()].join(' · '));
    } else if (slot.isRun && template != null) {
      if (template.purpose != null) details.add(runSessionPurposeName(template.purpose!));
      final target = templateTargetSummary(template);
      if (target.isNotEmpty) details.add(target);
      if (template.notes.trim().isNotEmpty) details.add(template.notes.trim());
    } else if (slot.isStrength && routine != null) {
      details.add(t.exerciseCount(routine.exerciseIds.length));
    }
    if (!missing && label.isNotEmpty) details.add(label);
    final subtitle = details.join(' · ');

    void start() {
      if (missing) return;
      if (slot.isRun) {
        final tpl = fit.intervalTemplateById(slot.runSessionId!);
        if (tpl == null) return;
        showRunStartSheet(context, template: tpl, programmeSlot: _ref);
      } else {
        final r = fit.routineById(slot.routineId!);
        if (r == null) return;
        fit.startRoutine(r, programmeSlot: _ref);
      }
    }

    return Container(
      key: ValueKey('programme-slot-$key'),
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: BoxDecoration(
        color: done ? gc.sageSoft : gc.bgRaised2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: done ? gc.sage.withValues(alpha: 0.45) : gc.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: done ? gc.sage.withValues(alpha: 0.18) : gc.bgRaised,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              done
                  ? PhosphorIconsFill.checkCircle
                  : slot.isRun
                      ? PhosphorIconsRegular.personSimpleRun
                      : PhosphorIconsRegular.barbell,
              size: 19,
              color: done ? gc.sage : (slot.isRun ? gc.accent : gc.info),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(14, weight: FontWeight.w700, color: done ? gc.textSecondary : gc.text),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(11.5, weight: FontWeight.w500, color: missing ? gc.warn : gc.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!done && !missing) ...[
                Semantics(
                  button: true,
                  label: '${t.runStart} $title',
                  child: Pressable(
                    key: ValueKey('programme-start-$key'),
                    onTap: start,
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: gc.ember, borderRadius: BorderRadius.circular(100)),
                      child: Text(
                        t.runStart,
                        style: AppTheme.f(11.5, weight: FontWeight.w800, color: gc.onEmber, letterSpacing: 0.8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (done)
                RoundAction(
                  key: ValueKey('programme-undo-$key'),
                  label: t.undo,
                  size: 34,
                  onTap: () => fit.undoProgrammeSlot(programme.id, weekIndex, weekday, slotIndex),
                  child: Icon(PhosphorIconsRegular.arrowCounterClockwise, size: 15, color: gc.sage),
                )
              else
                RoundAction(
                  key: ValueKey('programme-done-$key'),
                  label: t.programmeMarkDone,
                  size: 34,
                  onTap: () => fit.markProgrammeSlotDone(
                    programmeId: programme.id,
                    weekIndex: weekIndex,
                    weekday: weekday,
                    slotIndex: slotIndex,
                  ),
                  child: Icon(PhosphorIconsRegular.check, size: 15, color: gc.textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
  }

}
