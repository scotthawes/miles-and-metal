import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../ui_kit.dart';
import '../charts.dart';
import '../glass.dart';
import 'pr_card.dart';

class StrengthCard extends StatelessWidget {
  const StrengthCard({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final tracked = fit.trackedExercises;
    final id = fit.activeStrengthId;

    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.strength1rm,
              style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 14),
          if (id == null)
            Text(t.strengthEmpty, style: AppTheme.s(13, color: gc.textSecondary))
          else
            ..._chart(context, gc, id, tracked),
        ],
      ),
    );
  }

  List<Widget> _chart(
    BuildContext context,
    GymColors gc,
    String id,
    List<({String id, String name, int sessions})> tracked,
  ) {
    final history = fit.exerciseHistory(id).reversed.toList();
    final recent = history.length > 24 ? history.sublist(history.length - 24) : history;
    final series = [for (final h in recent) (h.ex.bestOneRm * 10).round() / 10];
    final first = series.first, last = series.last;
    final delta = last - first;
    final up = delta >= 0;
    final name = tracked.firstWhere((e) => e.id == id, orElse: () => tracked.first).name;
    final pickable = tracked.length > 1;

    return [
      Semantics(
        button: pickable,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pickable ? () => _pick(context, id, tracked) : null,
          child: Row(
            children: [
              PrThumb(id: id, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(t.catalogName(id, name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
              ),
              if (pickable) ...[
                const SizedBox(width: 8),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: gc.bgRaised2, shape: BoxShape.circle),
                  child: Icon(PhosphorIconsBold.caretDown, size: 13, color: gc.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          RichText(
            text: TextSpan(
              text: fit.weightValue(last),
              style: AppTheme.d(34, weight: FontWeight.w800, color: gc.text),
              children: [
                TextSpan(
                    text: ' ${fit.units}',
                    style: AppTheme.d(15, weight: FontWeight.w700, color: gc.textSecondary)),
              ],
            ),
          ),
          const Spacer(),
          if (delta.abs() >= 0.1)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                    color: up ? gc.sageSoft : gc.accentSoft, borderRadius: BorderRadius.circular(100)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(up ? PhosphorIconsBold.trendUp : PhosphorIconsBold.trendDown,
                      size: 12, color: up ? gc.sage : gc.accent),
                  const SizedBox(width: 4),
                  Text('${up ? '+' : ''}${fit.weightLabel(delta)}',
                      style: AppTheme.s(11.5, weight: FontWeight.w700, color: up ? gc.sage : gc.accent)),
                ]),
              ),
            ),
        ],
      ),
      if (fit.relativeStrength(id) case final rel?) ...[
        const SizedBox(height: 10),
        _relative(gc, rel),
      ],
      const SizedBox(height: 12),
      TrendChart(values: [for (final v in series) fit.toDisplayWeight(v)], height: 96, scale: fmt),
      const SizedBox(height: 8),
      Row(
        children: [
          Text(t.shortDate(recent.first.date),
              style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
          const Spacer(),
          Text(t.sessionCount(series.length),
              style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
          const Spacer(),
          Text(t.shortDate(recent.last.date),
              style: AppTheme.s(11, weight: FontWeight.w600, color: gc.textTertiary)),
        ],
      ),
    ];
  }

  Widget _relative(GymColors gc, ({double ratio, int level, double toNext}) rel) {
    return Semantics(
      label: '${t.timesBodyweight(decimalText(rel.ratio.toStringAsFixed(2)))} · ${t.dotsLevelName(rel.level)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(t.timesBodyweight(decimalText(rel.ratio.toStringAsFixed(2))),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.s(12.5, weight: FontWeight.w600, color: gc.textSecondary)),
            ),
            const SizedBox(width: 8),
            Text(t.dotsLevelName(rel.level),
                style: AppTheme.f(12, weight: FontWeight.w700, color: gc.brass)),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            for (var i = 0; i < 5; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SizedBox(
                    height: 4,
                    child: ColoredBox(
                      color: gc.bgRaised2,
                      child: FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: i < rel.level ? 1 : (i == rel.level ? rel.toNext : 0),
                        heightFactor: 1,
                        child: ColoredBox(color: gc.brass),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  void _pick(BuildContext context, String current, List<({String id, String name, int sessions})> tracked) {
    showAppSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheet) {
        final gc = sheet.gc;
        return Container(
          padding: sheetPad(sheet),
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
          decoration: sheetDecoration(gc),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              SheetTitle(sentenceCase(t.strength1rm)),
              const SizedBox(height: 14),
              Flexible(
                child: OptionGroup(
                  [
                    for (final e in tracked)
                      OptionItem(
                        t.catalogName(e.id, e.name),
                        leading: PrThumb(id: e.id, size: 34),
                        detail: t.sessionCount(e.sessions),
                        selected: e.id == current,
                        onTap: () {
                          fit.setStrengthExercise(e.id);
                          Navigator.of(sheet).pop();
                        },
                      ),
                  ],
                  scroll: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

