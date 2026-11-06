import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/ui_kit.dart';
import '../analysis/zones.dart';
import '../model/run_session.dart';
import 'run_start_sheet.dart' show runTypeName;

class HrSettingsScreen extends StatefulWidget {
  const HrSettingsScreen({super.key});

  @override
  State<HrSettingsScreen> createState() => _HrSettingsScreenState();
}

class _HrSettingsScreenState extends State<HrSettingsScreen> {
  int? _healthResting;

  @override
  void initState() {
    super.initState();
    _loadHealthResting();
  }

  Future<void> _loadHealthResting() async {
    final value = await fit.healthRestingHr();
    if (mounted) setState(() => _healthResting = value);
  }

  int get _max => fit.maxHr ?? defaultMaxHr(fit.profile.age);

  int get _resting => fit.restingHr ?? 60;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final model = fit.zoneModel;
    return RiseScope(
      id: 'hr-settings',
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: riseAll([
              Row(children: [
                RoundAction(
                  label: t.back,
                  onTap: fit.popRoute,
                  child: Icon(PhosphorIconsBold.caretLeft, size: 16, color: gc.text),
                ),
              ]),
              const SizedBox(height: 18),
              Text(t.hrTitle,
                  style: AppTheme.f(32, weight: FontWeight.w800, color: gc.text, letterSpacing: -0.9, height: 1.05)),
              const SizedBox(height: 20),
              _card(gc, [
                _stepper(gc, t.hrMaxHr, _max, () => fit.setMaxHr(_max - 1), () => fit.setMaxHr(_max + 1)),
                _divider(gc),
                _stepper(gc, t.hrRestingHr, _resting, () => fit.setRestingHr(_resting - 1),
                    () => fit.setRestingHr(_resting + 1)),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 10),
                  child: _healthResting == null
                      ? Text(t.hrRestingFallback,
                          style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary))
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => fit.setRestingHr(_healthResting),
                          child: Text('${t.hrUseHealth} · $_healthResting',
                              style: AppTheme.f(12, weight: FontWeight.w600, color: gc.accent)),
                        ),
                ),
              ]),
              const SizedBox(height: 22),
              Text(t.hrZones.toUpperCase(),
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
              const SizedBox(height: 8),
              _card(gc, [
                for (var zone = 1; zone <= ZoneModel.zoneCount; zone++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(children: [
                      SizedBox(
                        width: 42,
                        child: Text(t.hrZoneShort(zone),
                            style: AppTheme.f(13, weight: FontWeight.w700, color: gc.accent)),
                      ),
                      Expanded(
                        child: Text('${model.bounds[zone - 1]}–${model.upperFor(zone)}',
                            style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                      ),
                      Text(t.hrBpm,
                          style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textTertiary)),
                    ]),
                  ),
              ]),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(
                  child: Text(t.hrBands.toUpperCase(),
                      style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: fit.resetZoneBands,
                  child: Text(t.hrBandReset,
                      style: AppTheme.f(11, weight: FontWeight.w700, color: gc.accent, letterSpacing: 1)),
                ),
              ]),
              const SizedBox(height: 8),
              _card(gc, [
                for (final type in RunType.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(runTypeName(type),
                            style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _bandChip(gc, type, 0, t.hrBandDefault),
                            for (var zone = 1; zone <= ZoneModel.zoneCount; zone++)
                              _bandChip(gc, type, zone, t.hrZoneShort(zone)),
                          ],
                        ),
                      ],
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bandChip(GymColors gc, RunType type, int zone, String label) {
    final selected = fit.zoneBand(type) == zone;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => fit.setZoneBand(type, zone),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? gc.accent : gc.bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(label,
            style: AppTheme.f(12, weight: FontWeight.w700,
                color: selected ? gc.onEmber : gc.textSecondary)),
      ),
    );
  }

  Widget _stepper(GymColors gc, String label, int value, VoidCallback minus, VoidCallback plus) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(child: Text(label, style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text))),
          _step(gc, '−', minus),
          SizedBox(
            width: 58,
            child: Text('$value',
                textAlign: TextAlign.center,
                style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
          ),
          _step(gc, '+', plus),
        ]),
      );

  Widget _step(GymColors gc, String sign, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: gc.bg, shape: BoxShape.circle),
          child: Text(sign, style: AppTheme.f(17, weight: FontWeight.w700, color: gc.text)),
        ),
      );

  Widget _divider(GymColors gc) => Divider(height: 1, color: gc.textTertiary.withValues(alpha: 0.12));

  Widget _card(GymColors gc, List<Widget> rows) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      );
}
