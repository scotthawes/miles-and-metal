import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';

Future<void> showTrainingProfileSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => const TrainingProfileSheet(),
);

class TrainingProfileSheet extends StatelessWidget {
  const TrainingProfileSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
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
              Icon(PhosphorIconsFill.target, size: 17, color: gc.sage),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.trainProfileTitle,
                  style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.trainProfileHint,
            style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 18),
          const TrainingProfileChoices(),
          const SizedBox(height: 18),
          PrimaryButton(label: t.done, onTap: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

class TrainingProfileChoices extends StatefulWidget {
  const TrainingProfileChoices({super.key});

  @override
  State<TrainingProfileChoices> createState() => _TrainingProfileChoicesState();
}

class _TrainingProfileChoicesState extends State<TrainingProfileChoices> {
  void _tap(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final aims = <(String, String)>[
      if (fit.trainsLift) ('strength', t.trainAimStrength),
      if (fit.trainsDistance) ('distance', t.trainAimDistance),
      if (fit.trainsLift && fit.trainsDistance) ('both', t.trainAimBoth),
      ('health', t.trainAimHealth),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _groupLabel(gc, t.trainProfileAsk),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in [
              ('lift', t.trainLifting),
              ('run', t.trainRunning),
              ('ride', t.trainCycling),
            ])
              Pill(
                label: label,
                bg: fit.disciplines.contains(id) ? gc.ember : gc.bgRaised,
                fg: fit.disciplines.contains(id) ? gc.onEmber : gc.textSecondary,
                onTap: () => _tap(() => fit.toggleDiscipline(id)),
                hPad: 14,
                vPad: 8,
                fontSize: 12.5,
              ),
          ],
        ),
        const SizedBox(height: 20),
        _groupLabel(gc, t.trainProfileAim),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in aims)
              Pill(
                label: label,
                bg: fit.aim == id ? gc.ember : gc.bgRaised,
                fg: fit.aim == id ? gc.onEmber : gc.textSecondary,
                onTap: () => _tap(() => fit.setAim(id)),
                hPad: 14,
                vPad: 8,
                fontSize: 12.5,
              ),
          ],
        ),
      ],
    );
  }

  Widget _groupLabel(GymColors gc, String text) => Text(
    text.toUpperCase(),
    style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2),
  );
}
