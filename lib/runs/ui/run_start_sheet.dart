import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/svg_icon.dart';
import '../../widgets/ui_kit.dart';
import '../model/run_session.dart';

class RunSetup {
  static RunSport sport = RunSport.run;
  static RunType type = RunType.free;

  static void reset() {
    sport = RunSport.run;
    type = RunType.free;
  }
}

String runTypeName(RunType type) => switch (type) {
      RunType.base => t.runTypeBase,
      RunType.threshold => t.runTypeThreshold,
      RunType.vo2max => t.runTypeVo2,
      RunType.anaerobic => t.runTypeAnaerobic,
      RunType.sprint => t.runTypeSprint,
      RunType.free => t.runTypeFree,
    };

void showRunStartSheet(BuildContext context) {
  showAppSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _RunStartSheet(),
  );
}

class _RunStartSheet extends StatefulWidget {
  const _RunStartSheet();

  @override
  State<_RunStartSheet> createState() => _RunStartSheetState();
}

class _RunStartSheetState extends State<_RunStartSheet> {
  RunSport _sport = RunSport.run;
  RunType _type = RunType.free;

  void _start() {
    RunSetup.sport = _sport;
    RunSetup.type = _type;
    Navigator.of(context).pop();
    fit.pushRoute('run');
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.82),
      padding: sheetPad(context),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(t.runStartTitle, style: AppTheme.f(21, weight: FontWeight.w700, color: gc.text)),
          const SizedBox(height: 18),
          SegToggle([
            SegOption(t.runSportRun, _sport == RunSport.run, () => setState(() => _sport = RunSport.run)),
            SegOption(t.runSportRide, _sport == RunSport.ride, () => setState(() => _sport = RunSport.ride)),
          ]),
          const SizedBox(height: 18),
          Text(t.runTypeTitle.toUpperCase(),
              style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in RunType.values)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _type = type),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: _type == type ? gc.accent : gc.bgRaised,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      runTypeName(type),
                      style: AppTheme.f(13, weight: FontWeight.w600,
                          color: _type == type ? gc.onEmber : gc.textSecondary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: t.runStart,
            icon: Ic.play,
            onTap: _start,
          ),
        ],
      ),
    );
  }
}
