import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/svg_icon.dart';
import '../../widgets/ui_kit.dart';
import '../analysis/zones.dart';
import '../intervals/interval_model.dart';
import '../intervals/interval_names.dart';
import '../model/run_session.dart';
import '../programmes/programme_model.dart';
import '../recorder/hr_source.dart';
import '../recorder/location_source.dart';
import '../recorder/run_recorder.dart';
import '../store/run_store.dart';
import 'interval_builder_screen.dart';

class RunSetup {
  static RunSport sport = RunSport.run;
  static RunType type = RunType.free;
  static bool autoPause = false;
  static bool treadmill = false;
  static IntervalTemplate? interval;
  static Map<String, dynamic>? checkpoint;
  static ProgrammeSlotRef? programmeSlot;
  static String? shoeId;

  static RunRecorder recorder({required LocationSource location, HrSource? hr}) {
    final pause = treadmill ? false : autoPause;
    final source = treadmill ? RunSource.manual : RunSource.gps;
    final saved = checkpoint;
    if (saved == null) {
      return RunRecorder(
        location: location,
        hrSource: hr,
        type: type,
        sport: sport,
        source: source,
        autoPause: pause,
        shoeId: sport == RunSport.run ? shoeId : null,
      );
    }
    final restoredSport = RunSport.values.firstWhere((s) => s.name == saved['sport'], orElse: () => sport);
    return RunRecorder.restore(
      location: location,
      hrSource: hr,
      autoPause: pause,
      source: source,
      checkpoint: saved,
      sport: restoredSport,
      type: RunType.values.firstWhere((v) => v.name == saved['type'], orElse: () => type),
      shoeId: restoredSport == RunSport.run ? (saved['shoeId'] as String?) ?? shoeId : null,
    );
  }

  static void reset() {
    sport = RunSport.run;
    type = RunType.free;
    autoPause = false;
    treadmill = false;
    interval = null;
    checkpoint = null;
    programmeSlot = null;
    shoeId = null;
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

/// Maps a run session's purpose to the recorder's RunType prefill.
RunType runTypeForPurpose(RunSessionPurpose? purpose) => switch (purpose) {
      RunSessionPurpose.recovery ||
      RunSessionPurpose.easy ||
      RunSessionPurpose.steady ||
      RunSessionPurpose.longRun ||
      RunSessionPurpose.marathonPace =>
        RunType.base,
      RunSessionPurpose.threshold => RunType.threshold,
      RunSessionPurpose.vo2max || RunSessionPurpose.speed => RunType.vo2max,
      RunSessionPurpose.test ||
      RunSessionPurpose.crossTraining ||
      RunSessionPurpose.strength ||
      RunSessionPurpose.other ||
      null =>
        RunType.free,
    };

void showRunStartSheet(BuildContext context, {IntervalTemplate? template, ProgrammeSlotRef? programmeSlot}) {
  showAppSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _RunStartSheet(template: template, programmeSlot: programmeSlot),
  );
}

class _RunStartSheet extends StatefulWidget {
  const _RunStartSheet({this.template, this.programmeSlot});

  final IntervalTemplate? template;
  final ProgrammeSlotRef? programmeSlot;

  @override
  State<_RunStartSheet> createState() => _RunStartSheetState();
}

class _RunStartSheetState extends State<_RunStartSheet> {
  RunSport _sport = RunSport.run;
  RunType _type = RunType.free;
  bool _autoPause = false;
  bool _treadmill = false;
  Map<String, dynamic>? _checkpoint;
  IntervalTemplate? _interval;
  String? _shoeId;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    if (template != null) {
      _interval = template;
      _sport = template.sport == 'ride' ? RunSport.ride : RunSport.run;
      _type = runTypeForPurpose(template.purpose);
    }
    _shoeId = fit.defaultShoeId;
    _loadCheckpoint();
  }

  Future<void> _loadCheckpoint() async {
    final checkpoint = await RunStore.instance.readCheckpoint();
    if (mounted) setState(() => _checkpoint = checkpoint);
  }

  void _start() {
    RunSetup.sport = _sport;
    RunSetup.type = _type;
    RunSetup.autoPause = _autoPause;
    RunSetup.treadmill = _treadmill;
    RunSetup.interval = _interval;
    RunSetup.checkpoint = null;
    RunSetup.programmeSlot = widget.programmeSlot;
    RunSetup.shoeId = _sport == RunSport.run ? _shoeId : null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    fit.pushRoute('run');
  }

  void _resume() {
    RunSetup.interval = null;
    RunSetup.programmeSlot = null;
    RunSetup.shoeId = null;
    RunSetup.checkpoint = _checkpoint;
    Navigator.of(context).popUntil((route) => route.isFirst);
    fit.pushRoute('run');
  }

  Future<void> _discard() async {
    await RunStore.instance.clearCheckpoint();
    if (mounted) setState(() => _checkpoint = null);
  }

  Widget _shoeChip(GymColors gc, String label, String? id) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _shoeId = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: _shoeId == id ? gc.accent : gc.bgRaised,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            label,
            style: AppTheme.f(13,
                weight: FontWeight.w600, color: _shoeId == id ? gc.onEmber : gc.textSecondary),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final band = bandFor(_type, fit.zoneModel, overrides: fit.zoneBands);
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
          if (_checkpoint != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.runResumeTitle, style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                  const SizedBox(height: 4),
                  Text(t.runResumeBody,
                      style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _resume,
                        child: Container(
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: gc.accent, borderRadius: BorderRadius.circular(21)),
                          child: Text(t.runResumeGo,
                              style: AppTheme.f(12, weight: FontWeight.w800, color: gc.onEmber, letterSpacing: 1)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _discard,
                        child: Container(
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: gc.bg, borderRadius: BorderRadius.circular(21)),
                          child: Text(t.runResumeDrop,
                              style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textSecondary, letterSpacing: 1)),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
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
          if (band != null) ...[
            const SizedBox(height: 12),
            Text(
              '${t.hrZoneShort(fit.zoneBand(_type))} · ${band.lowBpm}–${band.highBpm} ${t.hrBpm}',
              style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary),
            ),
          ],
          if (_sport == RunSport.run && fit.activeShoes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(t.shoesTitle.toUpperCase(),
                style: AppTheme.f(10.5,
                    weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _shoeChip(gc, t.shoeNone, null),
                for (final shoe in fit.activeShoes) _shoeChip(gc, shoe.name, shoe.id),
              ],
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _autoPause = !_autoPause),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.runAutoPause,
                        style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text)),
                    const SizedBox(height: 2),
                    Text(t.runAutoPauseHint,
                        style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
                  ],
                ),
              ),
              TinySwitch(on: _autoPause),
            ]),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _treadmill = !_treadmill),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.runTreadmill,
                        style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text)),
                    const SizedBox(height: 2),
                    Text(t.runTreadmillHint,
                        style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
                  ],
                ),
              ),
              TinySwitch(on: _treadmill),
            ]),
          ),
          if (fit.intervalTemplates.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(t.intervalTitle.toUpperCase(),
                style: AppTheme.f(10.5,
                    weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final template in fit.intervalTemplates)
                Pill(
                  label: template.name,
                  bg: _interval?.id == template.id ? gc.emberSoft : gc.bgRaised,
                  fg: _interval?.id == template.id ? gc.text : gc.textSecondary,
                  fontSize: 12,
                  hPad: 12,
                  vPad: 7,
                  onTap: () => setState(() => _interval = _interval?.id == template.id ? null : template),
                ),
            ]),
            if (_interval case final template?
                when template.purpose != null ||
                    template.notes.trim().isNotEmpty ||
                    templateTargetSummary(template).isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (template.purpose != null || templateTargetSummary(template).isNotEmpty)
                    Text(
                      [
                        if (template.purpose != null) runSessionPurposeName(template.purpose!),
                        if (templateTargetSummary(template).isNotEmpty) templateTargetSummary(template),
                      ].join(' · '),
                      style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textSecondary),
                    ),
                  if (template.notes.trim().isNotEmpty) ...[
                    if (template.purpose != null || templateTargetSummary(template).isNotEmpty)
                      const SizedBox(height: 4),
                    Text(template.notes.trim(),
                        style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.35)),
                  ],
                ]),
              ),
            ],
          ],
          const SizedBox(height: 10),
          GhostButton(
            label: t.intervalTitle,
            icon: PhosphorIconsRegular.timer,
            onTap: () => showIntervalBuilder(context),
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
