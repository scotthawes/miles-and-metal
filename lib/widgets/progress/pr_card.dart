import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../models/workout.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../exercise_media.dart';
import '../ui_kit.dart';

class PrThumb extends StatelessWidget {
  const PrThumb({required this.id, this.size = 44, super.key});

  final String id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final ex = fit.exerciseById(id);
    return SizedBox(
      width: size,
      height: size,
      child: ex == null
          ? Container(
              decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(size * 0.28)),
              child: Icon(PhosphorIconsRegular.barbell, size: size * 0.45, color: gc.textTertiary),
            )
          : ExerciseMedia(ex: ex, height: size, radius: size * 0.28, bordered: false),
    );
  }
}

class PrCard extends StatefulWidget {
  const PrCard(this.prs, {super.key});

  final List<PersonalRecord> prs;

  @override
  State<PrCard> createState() => _PrCardState();
}

class _PrCardState extends State<PrCard> {
  static const _shown = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final prs = widget.prs;
    final rows = _all ? prs : prs.take(_shown).toList();
    final hidden = prs.length - rows.length;
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(PhosphorIconsFill.trophy, size: 14, color: gc.accent),
            const SizedBox(width: 7),
            Expanded(
              child: Text(t.personalRecords,
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            ),
            Text('${prs.length}', style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textSecondary)),
          ]),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) _row(gc, rows[i], i, i < rows.length - 1 || hidden > 0),
              ],
            ),
          ),
          if (prs.length > _shown)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _all = !_all),
                child: SizedBox(
                  height: 44,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (!_all)
                      Text('+$hidden',
                          style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.textSecondary)),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: _all ? 0.5 : 0,
                      duration: const Duration(milliseconds: 240),
                      child: Icon(PhosphorIconsBold.caretDown, size: 13, color: gc.textSecondary),
                    ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(GymColors gc, PersonalRecord pr, int rank, bool border) {
    final medal = rank < 3 ? [gc.brass, gc.textSecondary, gc.accent][rank] : null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: border ? Border(bottom: BorderSide(color: gc.border.withValues(alpha: 0.6))) : null,
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PrThumb(id: pr.id),
              if (medal != null)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: medal,
                      shape: BoxShape.circle,
                      border: Border.all(color: gc.bgRaised, width: 2),
                    ),
                    child: Text('${rank + 1}', style: AppTheme.f(9, weight: FontWeight.w800, color: gc.bgRaised)),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.catalogName(pr.id, pr.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.s(14, weight: FontWeight.w600, color: gc.text, height: 1.25)),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(fit.recordDetail(pr),
                      maxLines: 1,
                      style: AppTheme.s(11.5, weight: FontWeight.w500, color: gc.textTertiary)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(fit.recordLabel(pr), style: AppTheme.d(19, weight: FontWeight.w800, color: gc.text)),
        ],
      ),
    );
  }
}

