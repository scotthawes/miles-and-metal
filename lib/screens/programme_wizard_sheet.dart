import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../runs/programmes/programme_catalogue.dart';
import '../runs/programmes/programme_generator.dart';
import '../runs/ui/run_screen.dart' show paceText;
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';

Future<ProgrammeGenerationResult?> showProgrammeWizard(
  BuildContext context, {
  required ProgrammeFamily family,
  required ProgrammeGoalType goalType,
  required RunDistanceGoal runGoal,
}) =>
    showAppSheet<ProgrammeGenerationResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProgrammeWizardSheet(
        family: family,
        initialGoalType: goalType,
        initialRunGoal: runGoal,
      ),
    );

class ProgrammeWizardSheet extends StatefulWidget {
  const ProgrammeWizardSheet({
    super.key,
    required this.family,
    required this.initialGoalType,
    required this.initialRunGoal,
  });

  final ProgrammeFamily family;
  final ProgrammeGoalType initialGoalType;
  final RunDistanceGoal initialRunGoal;

  @override
  State<ProgrammeWizardSheet> createState() => _ProgrammeWizardSheetState();
}

class _ProgrammeWizardSheetState extends State<ProgrammeWizardSheet> {
  late ProgrammeGoalType _goalType;
  late RunDistanceGoal _runGoal;
  late ProgrammeLevel _level;
  EquipmentTier _equipment = EquipmentTier.fullGym;
  late DateTime _startDate;
  DateTime? _eventDate;
  final Set<int> _availableDays = {};
  int _daysPerWeek = 4;
  int _currentRunDays = 0;
  int? _longDay;
  final Set<int> _strengthDays = {};
  late bool _maintenanceLifts;
  int _maxSession = 75;
  final TextEditingController _raceMinutes = TextEditingController();
  final TextEditingController _raceDistance = TextEditingController();
  final TextEditingController _weeklyRunKm = TextEditingController();
  final TextEditingController _liftDays = TextEditingController();
  String? _error;
  ProgrammeGenerationResult? _preview;
  bool _historyPrefilled = false;
  bool _moreOptions = false;
  bool _showAllWeeks = false;
  bool _showAbout = false;
  final Set<int> _expandedWeeks = {0};

  static const _dayOrder = [1, 2, 4, 6, 3, 5, 7];

  @override
  void initState() {
    super.initState();
    final family = widget.family;
    if (family.kind == ProgrammeFamilyKind.gym) {
      _goalType = ProgrammeGoalType.strength;
    } else if (family.kind == ProgrammeFamilyKind.hybrid) {
      _goalType = ProgrammeGoalType.hybrid;
    } else {
      _goalType = widget.initialGoalType == ProgrammeGoalType.running ||
              widget.initialGoalType == ProgrammeGoalType.hybrid
          ? widget.initialGoalType
          : ProgrammeGoalType.running;
    }
    _runGoal = widget.initialRunGoal;
    // 80/20's catalogue copy promises up to two maintenance strength days,
    // so its wizard defaults the lifts toggle ON; other running families
    // stay run-only unless the user opts in.
    _maintenanceLifts = family.id == 'research-80-20';
    final suggestion = fit.suggestProgrammeSetup(now: DateTime.now());
    _level = suggestion.level;
    _currentRunDays = suggestion.currentRunDaysPerWeek;
    _weeklyRunKm.text = _numText(suggestion.currentWeeklyRunKm);
    if (suggestion.currentLiftDaysPerWeek > 0) _liftDays.text = '${suggestion.currentLiftDaysPerWeek}';
    final raceMinutes = suggestion.recentRaceTimeSec == null ? null : suggestion.recentRaceTimeSec! / 60;
    if (raceMinutes != null) _raceMinutes.text = _numText(raceMinutes);
    if (suggestion.recentRaceDistanceKm != null) {
      _raceDistance.text = _numText(suggestion.recentRaceDistanceKm!);
    }
    _historyPrefilled = suggestion.currentWeeklyRunKm > 0 ||
        suggestion.currentRunDaysPerWeek > 0 ||
        suggestion.currentLiftDaysPerWeek > 0 ||
        suggestion.recentRaceTimeSec != null;
    if (family.isGym && family.template != null) {
      for (final day in family.template!.days) {
        if (day.weekday != null) _availableDays.add(day.weekday!);
      }
    }
    if (_availableDays.isEmpty) {
      final suggested = suggestion.currentRunDaysPerWeek + suggestion.currentLiftDaysPerWeek;
      final fallback = family.isGym
          ? (family.template?.days.length ?? 3)
          : (_goalType == ProgrammeGoalType.hybrid ? 6 : 4);
      final count = suggested >= 2 && suggested <= 6 ? suggested : fallback;
      _availableDays.addAll(_dayOrder.take(count.clamp(2, 6)));
    }
    _daysPerWeek = _availableDays.length;
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _raceMinutes.dispose();
    _raceDistance.dispose();
    _weeklyRunKm.dispose();
    _liftDays.dispose();
    super.dispose();
  }

  String _numText(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  List<ProgrammeGoalType> get _goalOptions => [
        for (final goal in ProgrammeGoalType.values)
          if (widget.family.appliesTo(goal)) goal,
      ];

  String _goalLabel(ProgrammeGoalType goal) => switch (goal) {
        ProgrammeGoalType.strength => t.programmeGoalGym,
        ProgrammeGoalType.running => t.programmeGoalRunning,
        ProgrammeGoalType.hybrid => t.programmeGoalBoth,
      };

  String _distanceLabel(RunDistanceGoal goal) => switch (goal) {
        RunDistanceGoal.generalBase => t.runTypeBase,
        RunDistanceGoal.fiveK => t.programmeDistance5k,
        RunDistanceGoal.tenK => t.programmeDistance10k,
        RunDistanceGoal.halfMarathon => t.programmeDistanceHalf,
        RunDistanceGoal.marathon => t.programmeDistanceMarathon,
      };

  String _levelLabel(ProgrammeLevel level) => switch (level) {
        ProgrammeLevel.beginner => t.diffBeginner,
        ProgrammeLevel.intermediate => t.diffIntermediate,
        ProgrammeLevel.advanced => t.diffAdvanced,
      };

  String _equipmentLabel(EquipmentTier tier) => switch (tier) {
        EquipmentTier.fullGym => t.programmeEquipmentFull,
        EquipmentTier.home => t.programmeEquipmentHome,
        EquipmentTier.bodyweight => t.equipBodyweight,
      };

  bool get _showsRunOptions => _goalType != ProgrammeGoalType.strength;
  bool get _showsStrengthPrefs => widget.family.isGym || _goalType == ProgrammeGoalType.hybrid;

  void _setDaysPerWeek(int days) {
    setState(() {
      _daysPerWeek = days.clamp(2, 6);
      while (_availableDays.length > _daysPerWeek) {
        final removable = _dayOrder.reversed.firstWhere(_availableDays.contains);
        _availableDays.remove(removable);
      }
      for (final day in _dayOrder) {
        if (_availableDays.length >= _daysPerWeek) break;
        _availableDays.add(day);
      }
      _preview = null;
    });
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _startDate : (_eventDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      } else {
        _eventDate = DateTime(picked.year, picked.month, picked.day);
      }
      _preview = null;
    });
  }

  bool _validate() {
    final fields = [_raceMinutes, _raceDistance, _weeklyRunKm, _liftDays];
    for (final controller in fields) {
      final text = controller.text.trim();
      if (text.isEmpty) continue;
      final ok = controller == _liftDays
          ? int.tryParse(text) != null
          : double.tryParse(text.replaceAll(',', '.')) != null;
      if (!ok) {
        setState(() => _error = t.programmeInvalidNumbers);
        return false;
      }
    }
    final raceMinutesText = _raceMinutes.text.trim();
    final raceDistanceText = _raceDistance.text.trim();
    final hasRaceMinutes = raceMinutesText.isNotEmpty;
    final hasRaceDistance = raceDistanceText.isNotEmpty;
    if (hasRaceMinutes != hasRaceDistance) {
      setState(() => _error = t.programmeRacePair);
      return false;
    }
    if (hasRaceMinutes && hasRaceDistance) {
      final minutes = _parseDouble(raceMinutesText)!;
      final distance = _parseDouble(raceDistanceText)!;
      if (minutes <= 0 || distance <= 0) {
        setState(() => _error = t.programmeRacePositive);
        return false;
      }
    }
    if (_availableDays.isEmpty) {
      setState(() => _error = t.programmeNeedDay);
      return false;
    }
    setState(() => _error = null);
    return true;
  }

  double? _parseDouble(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text.replaceAll(',', '.'));
  }

  int? _parseInt(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  ProgrammeSetup _buildSetup() {
    final raceMinutes = _parseDouble(_raceMinutes.text);
    final raceDistance = _parseDouble(_raceDistance.text);
    final weeklyKm = _parseDouble(_weeklyRunKm.text);
    final liftDays = _parseInt(_liftDays.text);
    final hasRace = raceMinutes != null && raceDistance != null && raceDistance > 0;
    return ProgrammeSetup(
      goalType: _goalType,
      runGoal: _goalType == ProgrammeGoalType.strength ? RunDistanceGoal.generalBase : _runGoal,
      eventDate: _eventDate,
      level: _level,
      recentRaceTimeSec: hasRace ? (raceMinutes * 60).round() : null,
      recentRaceDistanceKm: hasRace ? raceDistance : null,
      currentWeeklyRunKm: weeklyKm ?? 0,
      currentRunDaysPerWeek: _currentRunDays,
      currentLiftDaysPerWeek: liftDays ?? 0,
      availableWeekdays: {..._availableDays},
      preferredLongDay: _longDay,
      preferredStrengthDays: {..._strengthDays},
      maxSessionMinutes: _maxSession,
      equipment: _equipment,
      startDate: _startDate,
      familyId: widget.family.id,
      maintenanceLifts: _goalType == ProgrammeGoalType.running && _maintenanceLifts,
    );
  }

  void _generate() {
    if (!_validate()) return;
    final setup = _buildSetup();
    final result = fit.generateProgramme(setup, now: DateTime.now());
    setState(() {
      _preview = result;
      _moreOptions = false;
      _showAllWeeks = false;
      _showAbout = false;
      _expandedWeeks
        ..clear()
        ..add(0);
    });
  }

  String? get _derivedRacePace {
    final minutes = _parseDouble(_raceMinutes.text);
    final distance = _parseDouble(_raceDistance.text);
    if (minutes == null || distance == null || minutes <= 0 || distance <= 0) return null;
    final pace = paceText(minutes * 60 / distance);
    return pace == '—' ? null : pace;
  }

  void _save() {
    final result = _preview;
    if (result == null) return;
    fit.saveGeneratedProgramme(result, activate: true);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final preview = _preview;
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.94),
      padding: sheetPad(context).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Row(children: [
            if (preview != null)
              RoundAction(
                key: const ValueKey('wizard-back-edit'),
                label: t.back,
                onTap: () => setState(() => _preview = null),
                child: Icon(PhosphorIconsRegular.caretLeft, size: 15, color: gc.text),
              ),
            if (preview != null) const SizedBox(width: 10),
            Expanded(
              child: Text(
                preview == null ? t.programmeWizardTitle : t.programmePreviewAction,
                style: AppTheme.f(20, weight: FontWeight.w800, color: gc.text),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              key: const ValueKey('programme-wizard-scroll'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (preview == null) ..._setupBody(gc) else ..._previewBody(gc, preview),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (preview == null) _setupFooter(gc) else _previewFooter(gc),
        ],
      ),
    );
  }

  Widget _setupFooter(GymColors gc) => Container(
        key: const ValueKey('wizard-setup-footer'),
        padding: const EdgeInsets.only(top: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: gc.border.withValues(alpha: 0.6))),
        ),
        child: PrimaryButton(
          key: const ValueKey('wizard-preview'),
          label: t.programmePreviewAction,
          onTap: _generate,
        ),
      );

  Widget _previewFooter(GymColors gc) => Container(
        key: const ValueKey('wizard-footer'),
        padding: const EdgeInsets.only(top: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: gc.border.withValues(alpha: 0.6))),
        ),
        child: Row(children: [
          Expanded(
            child: _quietButton(
              key: const ValueKey('wizard-edit'),
              gc: gc,
              label: t.programmeEditSetup,
              onTap: () => setState(() => _preview = null),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton(
              key: const ValueKey('wizard-save'),
              label: t.programmeStartPlan,
              onTap: _save,
            ),
          ),
        ]),
      );

  List<Widget> _setupBody(GymColors gc) => [
        Text(widget.family.name,
            key: const ValueKey('wizard-family-name'),
            style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.textTertiary)),
        if (_historyPrefilled) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('wizard-history-hint'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(PhosphorIconsRegular.info, size: 14, color: gc.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  t.programmePrefilledHint,
                  style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35),
                ),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        _sectionLabel(gc, t.goal),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final goal in _goalOptions)
            _choice(
              key: ValueKey('wizard-goal-${goal.name}'),
              gc: gc,
              label: _goalLabel(goal),
              selected: _goalType == goal,
              onTap: () => setState(() {
                _goalType = goal;
                _preview = null;
              }),
            ),
        ]),
        if (_showsRunOptions) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final goal in RunDistanceGoal.values)
              _choice(
                key: ValueKey('wizard-distance-${goal.name}'),
                gc: gc,
                label: _distanceLabel(goal),
                selected: _runGoal == goal,
                onTap: () => setState(() {
                  _runGoal = goal;
                  _preview = null;
                }),
              ),
          ]),
          if (_goalType == ProgrammeGoalType.running) ...[
            const SizedBox(height: 8),
            if (widget.family.id == 'research-80-20')
              Text(t.programmeIncludesLifts,
                  key: const ValueKey('wizard-maintenance-lifts-fixed'),
                  style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary))
            else
              _choice(
                key: const ValueKey('wizard-maintenance-lifts'),
                gc: gc,
                label: t.programmeMaintenanceLifts,
                selected: _maintenanceLifts,
                onTap: () => setState(() {
                  _maintenanceLifts = !_maintenanceLifts;
                  _preview = null;
                }),
              ),
          ],
        ],
        const SizedBox(height: 16),
        _sectionLabel(gc, t.programmeExperience),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final level in ProgrammeLevel.values)
            _choice(
              key: ValueKey('wizard-level-${level.name}'),
              gc: gc,
              label: _levelLabel(level),
              selected: _level == level,
              onTap: () => setState(() {
                _level = level;
                _preview = null;
              }),
            ),
        ]),
        const SizedBox(height: 16),
        _sectionLabel(gc, t.programmeDaysPerWeekLabel),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var days = 2; days <= 6; days++)
            _choice(
              key: ValueKey('wizard-days-$days'),
              gc: gc,
              label: '$days',
              selected: _daysPerWeek == days,
              onTap: () => _setDaysPerWeek(days),
            ),
        ]),
        const SizedBox(height: 18),
        Pressable(
          key: const ValueKey('wizard-more-toggle'),
          onTap: () => setState(() => _moreOptions = !_moreOptions),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gc.border),
            ),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.programmeMoreOptions,
                        style: AppTheme.f(13, weight: FontWeight.w800, color: gc.text)),
                    const SizedBox(height: 2),
                    Text(t.programmeMoreOptionsHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.f(11, weight: FontWeight.w500, color: gc.textTertiary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                _moreOptions ? PhosphorIconsRegular.caretUp : PhosphorIconsRegular.caretDown,
                size: 15,
                color: gc.textSecondary,
              ),
            ]),
          ),
        ),
        if (_moreOptions) ...[
          const SizedBox(height: 10),
          _moreOptionsPanel(gc),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.warn)),
        ],
      ];

  Widget _moreOptionsPanel(GymColors gc) => Container(
        key: const ValueKey('wizard-more-panel'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionLabel(gc, t.programmeWeeklyVolume),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: _field(
                  key: const ValueKey('wizard-weekly-km'),
                  controller: _weeklyRunKm,
                  label: t.programmeWeeklyRunKm,
                  decimal: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  key: const ValueKey('wizard-lift-days-field'),
                  controller: _liftDays,
                  label: t.programmeLiftDays,
                  integer: true,
                ),
              ),
            ]),
            const SizedBox(height: 14),
            _sectionLabel(gc, t.programmeRecentRace),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: _field(
                  key: const ValueKey('wizard-race-minutes'),
                  controller: _raceMinutes,
                  label: t.programmeRaceMinutes,
                  decimal: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  key: const ValueKey('wizard-race-distance'),
                  controller: _raceDistance,
                  label: t.programmeRaceDistanceKm,
                  decimal: true,
                ),
              ),
            ]),
            if (_derivedRacePace != null) ...[
              const SizedBox(height: 6),
              Text(
                t.programmeRacePace(_derivedRacePace!),
                key: const ValueKey('wizard-race-pace'),
                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.accent),
              ),
            ],
            const SizedBox(height: 14),
            _sectionLabel(gc, t.programmeAvailableDays),
            const SizedBox(height: 8),
            _days(gc, prefix: 'available', selected: _availableDays, onTap: (day) {
              setState(() {
                if (!_availableDays.remove(day)) _availableDays.add(day);
                _daysPerWeek = _availableDays.length;
                _preview = null;
              });
            }),
            if (_showsRunOptions) ...[
              const SizedBox(height: 14),
              _sectionLabel(gc, t.programmeLongDay),
              const SizedBox(height: 8),
              _days(
                gc,
                prefix: 'long',
                selected: _longDay == null ? const <int>{} : {_longDay!},
                optional: true,
                onTap: (day) => setState(() {
                  _longDay = _longDay == day ? null : day;
                  _preview = null;
                }),
              ),
            ],
            if (_showsStrengthPrefs) ...[
              const SizedBox(height: 14),
              _sectionLabel(gc, t.programmeStrengthDays),
              const SizedBox(height: 8),
              _days(gc, prefix: 'strength', selected: _strengthDays, onTap: (day) {
                setState(() {
                  if (!_strengthDays.remove(day)) _strengthDays.add(day);
                  _preview = null;
                });
              }),
            ],
            const SizedBox(height: 14),
            _sectionLabel(gc, t.programmeMaxSessionMinutes),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final minutes in const [30, 45, 60, 75, 90, 120])
                _choice(
                  key: ValueKey('wizard-max-$minutes'),
                  gc: gc,
                  label: t.programmeMinutes(minutes),
                  selected: _maxSession == minutes,
                  onTap: () => setState(() {
                    _maxSession = minutes;
                    _preview = null;
                  }),
                ),
            ]),
            const SizedBox(height: 14),
            _sectionLabel(gc, t.equipmentLabel),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final tier in EquipmentTier.values)
                _choice(
                  key: ValueKey('wizard-equipment-${tier.name}'),
                  gc: gc,
                  label: _equipmentLabel(tier),
                  selected: _equipment == tier,
                  onTap: () => setState(() {
                    _equipment = tier;
                    _preview = null;
                  }),
                ),
            ]),
            const SizedBox(height: 14),
            _sectionLabel(gc, t.programmeStartDateTitle),
            const SizedBox(height: 8),
            _dateRow(
              key: const ValueKey('wizard-start-date'),
              gc: gc,
              value: t.longDate(_startDate),
              onTap: () => _pickDate(start: true),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _sectionLabel(gc, t.programmeEventDate)),
              if (_eventDate != null)
                GestureDetector(
                  key: const ValueKey('wizard-event-clear'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _eventDate = null;
                    _preview = null;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(t.programmeClear,
                        style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.accent)),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            _dateRow(
              key: const ValueKey('wizard-event-date'),
              gc: gc,
              value: _eventDate == null ? t.programmeNone : t.longDate(_eventDate!),
              onTap: () => _pickDate(start: false),
            ),
          ],
        ),
      );

  String _perWeekSummary(GeneratedWeekPreview? week) {
    if (week == null) return '';
    final runs = week.sessions.where((session) => session.kind == 'run').length;
    final lifts = week.sessions.length - runs;
    final parts = <String>[
      if (runs > 0) t.programmeRunsCount(runs),
      if (lifts > 0) t.programmeLiftsCount(lifts),
    ];
    if (parts.isEmpty) return '';
    return '${parts.join(' + ')} ${t.programmePerWeek}';
  }

  List<Widget> _previewBody(GymColors gc, ProgrammeGenerationResult result) {
    final programme = result.programme;
    final firstWeek = result.weeks.isEmpty ? null : result.weeks.first;
    final phases = <({String phase, int from, int to})>[];
    for (final week in result.weeks) {
      final phase = week.phase.trim().isEmpty ? '—' : week.phase.trim();
      if (phases.isNotEmpty && phases.last.phase == phase) {
        final last = phases.removeLast();
        phases.add((phase: phase, from: last.from, to: week.weekIndex + 1));
      } else {
        phases.add((phase: phase, from: week.weekIndex + 1, to: week.weekIndex + 1));
      }
    }
    final summary = _perWeekSummary(firstWeek);
    final meta = [
      if (summary.isNotEmpty) summary,
      if (_showsRunOptions) _distanceLabel(_runGoal),
    ].join(' · ');
    final phaseColors = [gc.accent, gc.brass, gc.accent, gc.sage];
    return [
      Container(
        key: const ValueKey('wizard-preview-summary'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.programmeWeekCount(programme.weeks.length).toUpperCase(),
                style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.3)),
            const SizedBox(height: 5),
            Text(programme.name,
                style: AppTheme.f(20, weight: FontWeight.w800, color: gc.text, height: 1.15)),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(meta,
                  style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary, height: 1.35)),
            ],
            // Scaling made visible: the longest session grows across the
            // plan (phase volume factors), which the raw week-1 preview
            // numbers alone do not show.
            if (_longRunGrowth(result) case final growth?) ...[
              const SizedBox(height: 4),
              Text(t.programmeLongRunGrowth(growth.$1, growth.$2),
                  key: const ValueKey('wizard-long-run-growth'),
                  style: AppTheme.f(12, weight: FontWeight.w700, color: gc.accent, height: 1.35)),
            ],
            if (_eventDate != null) ...[
              const SizedBox(height: 5),
              Text(
                t.programmeEventOn(t.longDate(_eventDate!)),
                key: const ValueKey('wizard-event-summary'),
                style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.accent),
              ),
            ],
            if (phases.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('wizard-phase-overview'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < phases.length; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        flex: phases[i].to - phases[i].from + 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(100),
                              child: Container(
                                height: 6,
                                color: phaseColors[i % phaseColors.length].withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              phases[i].phase.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.f(9.5,
                                  weight: FontWeight.w800, color: gc.textSecondary, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              phases[i].from == phases[i].to
                                  ? t.programmeWeek(phases[i].from)
                                  : t.programmeWeeksRange(phases[i].from, phases[i].to),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.f(9, weight: FontWeight.w600, color: gc.textTertiary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(t.programmeTrainingSuggestion,
                style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textSecondary, height: 1.35)),
          ],
        ),
      ),
      if (result.warnings.isNotEmpty) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: gc.warn.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gc.warn.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.programmeWarnings.toUpperCase(),
                  style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.warn, letterSpacing: 1.1)),
              const SizedBox(height: 6),
              for (final warning in result.warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $warning',
                      style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (firstWeek != null) _previewWeekCard(gc, firstWeek),
      if (_showAllWeeks)
        for (final week in result.weeks.skip(1)) _previewWeekCard(gc, week),
      if (result.weeks.length > 1) ...[
        Center(
          child: Pressable(
            key: const ValueKey('wizard-show-weeks'),
            onTap: () => setState(() {
              _showAllWeeks = !_showAllWeeks;
              if (!_showAllWeeks) {
                _expandedWeeks.removeWhere((index) => index != 0);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text(
                _showAllWeeks ? t.programmeHideExtraWeeks : t.programmeShowAllWeeks(result.weeks.length),
                style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.accent),
              ),
            ),
          ),
        ),
      ],
      if (result.sourceNotes.isNotEmpty) ...[
        Center(
          child: Pressable(
            key: const ValueKey('wizard-about-toggle'),
            onTap: () => setState(() => _showAbout = !_showAbout),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(t.programmeAboutPlan,
                  style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.textTertiary)),
            ),
          ),
        ),
        if (_showAbout)
          Container(
            key: const ValueKey('wizard-source-notes'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.programmeSource.toUpperCase(),
                    style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.1)),
                const SizedBox(height: 5),
                for (final note in result.sourceNotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(note,
                        style: AppTheme.f(11, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
                  ),
              ],
            ),
          ),
      ],
    ];
  }

  Widget _previewWeekCard(GymColors gc, GeneratedWeekPreview week) {
    final expanded = _expandedWeeks.contains(week.weekIndex);
    final meta = [
      if (week.targetRunKm != null) '${week.targetRunKm!.toStringAsFixed(1)} ${t.runKm}',
      t.programmeSessionsCount(week.sessions.length),
    ].join(' · ');
    return Container(
      key: ValueKey('wizard-week-${week.weekIndex}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            key: ValueKey('wizard-week-toggle-${week.weekIndex}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() {
              if (expanded) {
                _expandedWeeks.remove(week.weekIndex);
              } else {
                _expandedWeeks.add(week.weekIndex);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${t.programmeWeek(week.weekIndex + 1)} · ${week.phase}',
                    style: AppTheme.f(13.5, weight: FontWeight.w800, color: gc.text),
                  ),
                ),
                const SizedBox(width: 6),
                Text(meta, style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textTertiary)),
                const SizedBox(width: 6),
                Icon(
                  expanded ? PhosphorIconsRegular.caretDown : PhosphorIconsRegular.caretRight,
                  size: 14,
                  color: gc.textTertiary,
                ),
              ]),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(height: 1, color: gc.border.withValues(alpha: 0.45)),
                  const SizedBox(height: 6),
                  for (var i = 0; i < week.sessions.length; i++)
                    Padding(
                      key: ValueKey('wizard-week-session-${week.weekIndex}-$i'),
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Builder(builder: (context) {
                        final session = week.sessions[i];
                        return Row(children: [
                          SizedBox(
                            width: 34,
                            child: Text(t.weekdayInitial(session.weekday),
                                style: AppTheme.f(11, weight: FontWeight.w800, color: gc.accent)),
                          ),
                          Icon(
                            session.kind == 'run'
                                ? PhosphorIconsRegular.personSimpleRun
                                : PhosphorIconsRegular.barbell,
                            size: 14,
                            color: session.kind == 'run' ? gc.accent : gc.info,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(session.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.text)),
                          ),
                          const SizedBox(width: 8),
                          Text(t.programmeMinutes(session.estimatedMinutes),
                              style: AppTheme.f(11, weight: FontWeight.w500, color: gc.textTertiary)),
                        ]);
                      }),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionLabel(GymColors gc, String text) => Text(
        text.toUpperCase(),
        style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.3),
      );

  Widget _choice({
    required Key key,
    required GymColors gc,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Pill(
          key: key,
          label: label,
          bg: selected ? gc.ember : gc.bgRaised,
          fg: selected ? gc.onEmber : gc.textSecondary,
          fontSize: 12,
          hPad: 12,
          vPad: 7,
          onTap: onTap,
        ),
      );

  /// (first-week long run minutes, peak long run minutes) from the actual
  /// generated previews, or null when there is no long run or no growth.
  (int, int)? _longRunGrowth(ProgrammeGenerationResult result) {
    int? first;
    var peak = 0;
    for (final week in result.weeks) {
      for (final s in week.sessions) {
        if (s.kind == 'run' && s.title.contains('Long run')) {
          first ??= s.estimatedMinutes;
          if (s.estimatedMinutes > peak) peak = s.estimatedMinutes;
        }
      }
    }
    return first != null && peak > first ? (first, peak) : null;
  }

  Widget _days(
    GymColors gc, {
    required String prefix,
    required Set<int> selected,
    required void Function(int day) onTap,
    bool optional = false,
  }) =>
      Wrap(spacing: 6, runSpacing: 6, children: [
        if (optional)
          _choice(
            key: ValueKey('wizard-$prefix-auto'),
            gc: gc,
            label: t.autoValue,
            selected: selected.isEmpty,
            onTap: () {
              if (selected.isNotEmpty) onTap(selected.first);
            },
          ),
        for (var day = 1; day <= 7; day++)
          _choice(
            key: ValueKey('wizard-$prefix-$day'),
            gc: gc,
            label: t.weekdayInitial(day),
            selected: selected.contains(day),
            onTap: () => onTap(day),
          ),
      ]);

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    bool decimal = false,
    bool integer = false,
  }) {
    final gc = context.gc;
    return TextField(
      key: key,
      controller: controller,
      keyboardType: decimal || integer ? TextInputType.number : TextInputType.text,
      inputFormatters: decimal || integer
          ? [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]'))]
          : null,
      onChanged: (_) => setState(() => _preview = null),
      style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
        filled: true,
        fillColor: gc.bgRaised2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _dateRow({
    required Key key,
    required GymColors gc,
    required String value,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Icon(PhosphorIconsRegular.calendarBlank, size: 16, color: gc.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(value, style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text)),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
          ]),
        ),
      );

  Widget _quietButton({
    required Key key,
    required GymColors gc,
    required String label,
    required VoidCallback onTap,
  }) =>
      Pressable(
        key: key,
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(100)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text)),
        ),
      );
}
