import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/svg_icon.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../model/run_session.dart';
import 'run_start_sheet.dart' show runTypeName;

class RunSummaryChoice {
  const RunSummaryChoice.save(this.name) : discard = false;
  const RunSummaryChoice.discard()
      : name = '',
        discard = true;

  final String name;
  final bool discard;
}

Future<RunSummaryChoice?> showRunSummarySheet(BuildContext context, RunSession run) =>
    showAppSheet<RunSummaryChoice>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => RunSummarySheet(run: run),
    );

class RunSummarySheet extends StatefulWidget {
  const RunSummarySheet({super.key, required this.run});

  final RunSession run;

  @override
  State<RunSummarySheet> createState() => _RunSummarySheetState();
}

class _RunSummarySheetState extends State<RunSummarySheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.run.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(RunSummaryChoice.save(_name.text.trim()));

  @override
  Widget build(BuildContext context) => PopScope(canPop: false, child: _content(context));

  Widget _content(BuildContext context) {
    final gc = context.gc;
    final run = widget.run;
    return Container(
      padding: sheetPad(context),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(t.recapCardSummary,
              style: AppTheme.f(21, weight: FontWeight.w700, color: gc.text)),
          const SizedBox(height: 4),
          Text(
            '${runTypeName(run.type)} · ${(run.distanceM / 1000).toStringAsFixed(2)} ${t.runKm}',
            style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _stat(gc, t.runMoving, clockLabel(run.movingSec))),
            Expanded(child: _stat(gc, t.runSplits, '${run.splits.length}')),
            Expanded(child: _stat(gc, t.runLap, '${run.laps.length}')),
          ]),
          const SizedBox(height: 18),
          Text(t.nameLabel,
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: gc.bgRaised,
              borderRadius: BorderRadius.circular(18),
            ),
            child: TextField(
              controller: _name,
              style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text),
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          const SizedBox(height: 22),
          PrimaryButton(label: t.save, icon: Ic.checkBold, onTap: _save),
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(const RunSummaryChoice.discard()),
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: gc.bgRaised,
                borderRadius: BorderRadius.circular(23),
              ),
              child: Text(t.discard,
                  style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(GymColors gc, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: AppTheme.f(10,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(value, style: AppTheme.f(20, weight: FontWeight.w700, color: gc.text)),
        ],
      );
}
