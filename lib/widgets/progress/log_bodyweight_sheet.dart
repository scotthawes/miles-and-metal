import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../glass.dart';
import '../rolling_text.dart';
import '../ruler_picker.dart';
import '../ui_kit.dart';

void showLogBodyweightSheet(BuildContext context) {
  final start = fit.latestBodyweight?.kg ?? fit.profile.weightKg;
  showAppSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _LogBodyweightSheet(start: start),
  );
}

class _LogBodyweightSheet extends StatefulWidget {
  const _LogBodyweightSheet({required this.start});
  final double start;
  @override
  State<_LogBodyweightSheet> createState() => _LogBodyweightSheetState();
}

class _LogBodyweightSheetState extends State<_LogBodyweightSheet> {
  late double _shown = ((fit.toDisplayWeight(widget.start)) * 10).round() / 10;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom + MediaQuery.paddingOf(context).bottom),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 18),
          Text(t.logBodyweight,
              style: AppTheme.d(14, weight: FontWeight.w600, color: gc.text, letterSpacing: 2)),
          const SizedBox(height: 4),
          Text(t.trackWeight, style: AppTheme.s(13, color: gc.textSecondary)),
          const SizedBox(height: 18),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RollingText(decimalText(_shown.toStringAsFixed(1)),
                  style: AppTheme.f(52, weight: FontWeight.w800, color: gc.text, height: 1.1)),
              const SizedBox(width: 6),
              Text(fit.units, style: AppTheme.f(18, weight: FontWeight.w700, color: gc.textSecondary)),
            ],
          ),
          const SizedBox(height: 16),
          RulerPicker(
            value: _shown,
            min: fit.isLb ? 60 : 25,
            max: fit.isLb ? 660 : 300,
            step: 0.1,
            majorEvery: 10,
            label: (v) => '${v.round()}',
            onChanged: (v) => setState(() => _shown = v),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(PhosphorIconsRegular.notePencil, size: 16, color: gc.textTertiary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _note,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: gc.accent,
                  style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    hintText: t.bodyweightNoteHint,
                    hintStyle: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textTertiary),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: t.save,
            onTap: () {
              fit.addBodyweight(fit.fromDisplayWeight(_shown), note: _note.text);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

}

