import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../ui_kit.dart';

class BalanceCard extends StatefulWidget {
  const BalanceCard({super.key});

  @override
  State<BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<BalanceCard> {
  bool _why = false;

  String _name(String id) {
    final ex = fit.exerciseById(id);
    return ex == null ? id : t.catalogName(ex.id, ex.name);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final data = fit.structuralBalance;
    if (data == null) return const SizedBox.shrink();
    final behind = data.behind;
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(t.balanceTitle.toUpperCase(),
                style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          ),
          Semantics(
            button: true,
            label: t.balanceWhy,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _why = !_why),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(_why ? PhosphorIconsFill.info : PhosphorIconsRegular.info, size: 17, color: gc.textSecondary),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          behind == null
              ? t.balanceGood
              : t.balanceBehind(_name(behind),
                  fit.weightLabel(data.lifts.firstWhere((l) => l.id == behind).target - data.lifts.firstWhere((l) => l.id == behind).kg)),
          style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text, height: 1.3),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _why
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(t.balanceHint, style: AppTheme.s(12.5, color: gc.textSecondary, height: 1.4)),
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 14),
        for (final l in data.lifts) _row(gc, l, l.id == behind),
        const SizedBox(height: 4),
        Row(children: [
          Text(t.balanceBehindShort, style: AppTheme.s(11, color: gc.textTertiary)),
          const Spacer(),
          Text(t.balanceAheadShort, style: AppTheme.s(11, color: gc.textTertiary)),
        ]),
      ]),
    );
  }

  Widget _row(GymColors gc, ({String id, double kg, double target, double score}) l, bool behind) {
    final gap = l.target - l.kg;
    final even = l.score >= 0.95 && l.score <= 1.05;
    final color = behind ? gc.warn : (l.score < 0.95 ? Color.lerp(gc.textSecondary, gc.warn, 0.4)! : gc.sage);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(_name(l.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(13, weight: FontWeight.w600, color: gc.text)),
          ),
          const SizedBox(width: 8),
          Text(
              even
                  ? t.balanceEven
                  : gap > 0
                      ? '−${fit.weightLabel(gap)}'
                      : '+${fit.weightLabel(-gap)}',
              style: AppTheme.f(12, weight: FontWeight.w700, color: even ? gc.textSecondary : color)),
        ]),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final pos = ((l.score - 0.6) / 0.8).clamp(0.0, 1.0);
          return SizedBox(
            height: 12,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                right: 0,
                top: 4,
                height: 4,
                child: DecoratedBox(
                    decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(2))),
              ),
              Positioned(
                left: w / 2 - 1,
                top: 0,
                width: 2,
                height: 12,
                child: ColoredBox(color: gc.textTertiary.withValues(alpha: 0.6)),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween(end: pos),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) {
                  final x = w * v, mid = w / 2;
                  return Positioned(
                    left: x < mid ? x : mid,
                    width: (x - mid).abs(),
                    top: 4,
                    height: 4,
                    child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
                  );
                },
              ),
            ]),
          );
        }),
      ]),
    );
  }
}

