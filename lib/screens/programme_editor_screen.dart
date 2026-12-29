import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/l10n.dart';
import '../models/workout.dart';
import '../runs/programmes/programme_model.dart';
import '../runs/ui/interval_builder_screen.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/entrance.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';

Future<void> shareProgrammePack(Programme programme) async {
  try {
    final dir = await getTemporaryDirectory();
    final slug = programme.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final file = File('${dir.path}/miles-metal-programme-${slug.isEmpty ? 'plan' : slug}.json');
    await file.writeAsString(fit.exportSingleProgrammeJson(programme));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: programme.name,
      text: programme.name,
    ));
  } catch (_) {}
}

class ProgrammeEditorScreen extends StatefulWidget {
  const ProgrammeEditorScreen({super.key});

  @override
  State<ProgrammeEditorScreen> createState() => _ProgrammeEditorScreenState();
}

class _ProgrammeEditorScreenState extends State<ProgrammeEditorScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final Map<int, TextEditingController> _phaseControllers = {};
  String? _loadedId;
  int _selectedWeek = 0;
  bool _planSettingsOpen = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final controller in _phaseControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncControllers(Programme programme) {
    if (_loadedId == programme.id) return;
    _loadedId = programme.id;
    _name.text = programme.name;
    _notes.text = programme.notes;
    _selectedWeek = 0;
    _planSettingsOpen = false;
    _resetPhaseControllers();
  }

  void _resetPhaseControllers() {
    for (final controller in _phaseControllers.values) {
      controller.dispose();
    }
    _phaseControllers.clear();
  }

  TextEditingController _phaseController(int index, ProgrammeWeek week) =>
      _phaseControllers.putIfAbsent(index, () => TextEditingController(text: week.phase));

  Future<void> _pickStartDate(Programme programme) async {
    final initial = programme.startDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null || !mounted) return;
    fit.setProgrammeStartDate(programme.id, picked);
  }

  Future<void> _deleteProgramme(Programme programme) async {
    final ok = await askConfirm(
      context,
      title: t.programmeDeleteProgrammeTitle,
      body: t.programmeDeleteProgrammeBody,
      confirmLabel: t.delete,
      danger: true,
    );
    if (!ok || !mounted) return;
    fit.deleteProgramme(programme.id);
    fit.closeProgrammeEditor();
  }

  void _structuralChange(bool changed, {int? selectWeek}) {
    if (!changed) return;
    setState(() {
      _resetPhaseControllers();
      if (selectWeek != null) _selectedWeek = selectWeek;
    });
  }

  @override
  Widget build(BuildContext context) {
    return RiseScope(
      id: 'programme-edit',
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: fit,
          builder: (context, _) {
            final gc = context.gc;
            final id = fit.editingProgrammeId;
            final programme = id == null ? null : fit.programmeById(id);
            if (programme == null) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ScreenHeader(
                      title: t.programmeEditTitle,
                      onBack: fit.closeProgrammeEditor,
                      titleSize: 22,
                    ),
                    const SizedBox(height: 30),
                    Text(t.programmeMissing,
                        style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary)),
                  ],
                ),
              );
            }
            _syncControllers(programme);
            final active = fit.activeProgrammeId == programme.id;
            final weekCount = programme.weeks.length;
            final selectedWeek = weekCount == 0 ? 0 : _selectedWeek.clamp(0, weekCount - 1);
            _selectedWeek = selectedWeek;
            return SingleChildScrollView(
              key: const PageStorageKey('programme-edit'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: riseAll([
                  ScreenHeader(
                    title: t.programmeScheduleTitle,
                    onBack: fit.closeProgrammeEditor,
                    titleSize: 22,
                  ),
                  const SizedBox(height: 16),
                  _settingsToggle(gc, programme),
                  if (_planSettingsOpen) ...[
                    const SizedBox(height: 8),
                    _settingsCard(context, gc, programme, active),
                  ],
                  const SizedBox(height: 14),
                  if (weekCount > 0) ...[
                    _weekNavigator(gc, weekCount, selectedWeek),
                    const SizedBox(height: 10),
                    _weekCard(context, gc, programme, selectedWeek),
                    const SizedBox(height: 12),
                  ],
                  if (!programme.isMyWeeklyPlan) ...[
                    const SizedBox(height: 4),
                    GhostButton(
                      key: const ValueKey('editor-week-add'),
                      label: t.programmeAddWeek,
                      icon: PhosphorIconsRegular.plus,
                      onTap: () {
                        final before = programme.weeks.length;
                        final phase = programme.weeks.isEmpty ? 'Base' : programme.weeks.last.phase;
                        _structuralChange(
                          fit.addProgrammeWeek(programme.id, phase: phase),
                          selectWeek: before,
                        );
                      },
                    ),
                  ],
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _settingsToggle(GymColors gc, Programme programme) {
    final name = programme.isMyWeeklyPlan
        ? t.myWeeklyPlanName
        : (programme.name.isEmpty ? t.programmeNewName : programme.name);
    final start = programme.startDate == null
        ? t.programmeStartDateTitle
        : t.programmeStartDate(t.longDate(programme.startDate!));
    return Pressable(
      key: const ValueKey('editor-plan-settings'),
      onTap: () => setState(() => _planSettingsOpen = !_planSettingsOpen),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.programmePlanSettings,
                    style: AppTheme.f(13.5, weight: FontWeight.w800, color: gc.text)),
                const SizedBox(height: 2),
                Text('$name · $start',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(11, weight: FontWeight.w500, color: gc.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            _planSettingsOpen ? PhosphorIconsRegular.caretUp : PhosphorIconsRegular.caretRight,
            size: 15,
            color: gc.textSecondary,
          ),
        ]),
      ),
    );
  }

  Widget _settingsCard(BuildContext context, GymColors gc, Programme programme, bool active) {
    final sourceLine = [
      if ((programme.source ?? '').trim().isNotEmpty) programme.source!.trim(),
      if ((programme.licence ?? '').trim().isNotEmpty) programme.licence!.trim(),
    ].join(' · ');
    return Container(
      key: const ValueKey('editor-settings-panel'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(
                programme.isMyWeeklyPlan ? t.myWeeklyPlanName : (programme.name.isEmpty ? t.programmeNewName : programme.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textTertiary),
              ),
            ),
            if (active)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: gc.sageSoft, borderRadius: BorderRadius.circular(100)),
                child: Text(t.actActive.toUpperCase(),
                    style: AppTheme.f(10, weight: FontWeight.w800, color: gc.sage, letterSpacing: 0.8)),
              )
            else
              Pill(
                key: const ValueKey('editor-activate'),
                label: t.programmeActivate,
                bg: gc.emberSoft,
                fg: gc.text,
                fontSize: 11.5,
                hPad: 11,
                vPad: 6,
                onTap: () => fit.setActiveProgramme(programme.id),
              ),
          ]),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('editor-name'),
            controller: _name,
            onChanged: (value) => fit.renameProgramme(programme.id, value),
            style: AppTheme.f(17, weight: FontWeight.w800, color: gc.text),
            decoration: _fieldDecoration(gc, t.programmeNameLabel),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('editor-notes'),
            controller: _notes,
            maxLines: 3,
            onChanged: (value) => fit.setProgrammeNotes(programme.id, value),
            style: AppTheme.f(13, weight: FontWeight.w500, color: gc.text),
            decoration: _fieldDecoration(gc, t.notes),
          ),
          if (sourceLine.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(sourceLine,
                style: AppTheme.f(10.5, weight: FontWeight.w500, color: gc.textTertiary, height: 1.3)),
          ],
          if (!programme.isMyWeeklyPlan) ...[
            const SizedBox(height: 10),
            GestureDetector(
              key: const ValueKey('editor-start-date'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _pickStartDate(programme),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Icon(PhosphorIconsRegular.calendarBlank, size: 15, color: gc.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      programme.startDate == null
                          ? t.programmeStartDateTitle
                          : t.programmeStartDate(t.longDate(programme.startDate!)),
                      style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.text),
                    ),
                  ),
                  Text(t.editEntry, style: AppTheme.f(12, weight: FontWeight.w700, color: gc.accent)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Pill(
                key: const ValueKey('editor-share'),
                label: t.share,
                bg: gc.bgRaised2,
                fg: gc.accent,
                fontSize: 12,
                hPad: 12,
                vPad: 7,
                onTap: () => shareProgrammePack(programme),
              ),
              Pill(
                key: const ValueKey('editor-delete'),
                label: t.delete,
                bg: gc.danger.withValues(alpha: 0.14),
                fg: gc.danger,
                fontSize: 12,
                hPad: 12,
                vPad: 7,
                onTap: () => _deleteProgramme(programme),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration(GymColors gc, String label) => InputDecoration(
        labelText: label,
        labelStyle: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
        filled: true,
        fillColor: gc.bgRaised2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      );

  Widget _weekNavigator(GymColors gc, int weekCount, int weekIndex) {
    final canPrev = weekIndex > 0;
    final canNext = weekIndex < weekCount - 1;
    return Container(
      key: const ValueKey('editor-week-nav'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Opacity(
          opacity: canPrev ? 1 : 0.3,
          child: IgnorePointer(
            ignoring: !canPrev,
            child: RoundAction(
              key: const ValueKey('editor-week-prev'),
              label: t.programmePrevWeek,
              size: 40,
              onTap: () => setState(() => _selectedWeek = weekIndex - 1),
              child: Icon(PhosphorIconsRegular.caretLeft, size: 16, color: gc.text),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Text(
              t.programmeWeekOf(weekIndex + 1, weekCount),
              style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text),
            ),
          ),
        ),
        Opacity(
          opacity: canNext ? 1 : 0.3,
          child: IgnorePointer(
            ignoring: !canNext,
            child: RoundAction(
              key: const ValueKey('editor-week-next'),
              label: t.programmeNextWeek,
              size: 40,
              onTap: () => setState(() => _selectedWeek = weekIndex + 1),
              child: Icon(PhosphorIconsRegular.caretRight, size: 16, color: gc.text),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _weekCard(BuildContext context, GymColors gc, Programme programme, int weekIndex) {
    final week = programme.weeks[weekIndex];
    final canDeleteWeek = !programme.isMyWeeklyPlan && programme.weeks.length > 1;
    final days = [
      for (var weekday = 1; weekday <= 7; weekday++)
        if (week.slotsOn(weekday).isNotEmpty) weekday,
    ];
    return Container(
      key: ValueKey('editor-week-$weekIndex'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                key: ValueKey('editor-phase-$weekIndex'),
                controller: _phaseController(weekIndex, week),
                onChanged: (value) => fit.setProgrammeWeekPhase(programme.id, weekIndex, value),
                style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.text),
                decoration: _fieldDecoration(gc, t.programmePhase),
              ),
            ),
            if (!programme.isMyWeeklyPlan) ...[
              const SizedBox(width: 8),
              RoundAction(
                key: ValueKey('editor-week-duplicate-$weekIndex'),
                label: t.programmeDuplicateWeek,
                size: 40,
                onTap: () {
                  _structuralChange(
                    fit.duplicateProgrammeWeek(programme.id, weekIndex),
                    selectWeek: weekIndex + 1,
                  );
                },
                child: Icon(PhosphorIconsRegular.copySimple, size: 15, color: gc.textSecondary),
              ),
              if (canDeleteWeek) ...[
                const SizedBox(width: 6),
                RoundAction(
                  key: ValueKey('editor-week-delete-$weekIndex'),
                  label: t.programmeDeleteWeek,
                  size: 40,
                  onTap: () {
                    final before = programme.weeks.length;
                    _structuralChange(
                      fit.deleteProgrammeWeek(programme.id, weekIndex),
                      selectWeek: weekIndex.clamp(0, before - 2),
                    );
                  },
                  child: Icon(PhosphorIconsRegular.trash, size: 15, color: gc.danger),
                ),
              ],
            ],
          ]),
          const SizedBox(height: 8),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              child: Text(t.programmeNoSessionsWeek,
                  style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary)),
            )
          else
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _dayBlock(context, gc, programme, weekIndex, days[i], week.slotsOn(days[i])),
            ],
          const SizedBox(height: 10),
          Pressable(
            key: const ValueKey('editor-add-session'),
            onTap: () => _addSession(context, programme, weekIndex),
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(100)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(PhosphorIconsRegular.plus, size: 16, color: gc.ember),
                  const SizedBox(width: 8),
                  Text(titleCase(t.programmeAddSlot),
                      style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addSession(BuildContext context, Programme programme, int weekIndex) async {
    final day = await showAppSheet<int>(
      context: context,
      builder: (sheetContext) => _DayPickerSheet(
        programmeId: programme.id,
        weekIndex: weekIndex,
      ),
    );
    if (!context.mounted || day == null) return;
    _openSlotSheet(context, programmeId: programme.id, weekIndex: weekIndex, weekday: day);
  }

  Widget _dayBlock(
    BuildContext context,
    GymColors gc,
    Programme programme,
    int weekIndex,
    int weekday,
    List<ProgrammeSlot> slots,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.weekday(weekday).toUpperCase(),
            style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.1)),
        for (var i = 0; i < slots.length; i++) ...[
          const SizedBox(height: 5),
          _slotRow(context, gc, programme, weekIndex, weekday, i, slots[i]),
        ],
      ],
    );
  }

  Widget _slotRow(
    BuildContext context,
    GymColors gc,
    Programme programme,
    int weekIndex,
    int weekday,
    int slotIndex,
    ProgrammeSlot slot,
  ) {
    final template = slot.isRun ? fit.intervalTemplateById(slot.runSessionId!) : null;
    final routine = slot.isStrength ? fit.routineById(slot.routineId!) : null;
    final missing = fit.isProgrammeSlotMissing(slot);
    final ref = slot.isRun ? slot.runSessionId : slot.routineId;
    var title = slot.isRun
        ? (template?.name ?? (slot.label.trim().isNotEmpty ? slot.label : ref ?? ''))
        : (routine != null ? fit.routineTitle(routine) : (slot.label.trim().isNotEmpty ? slot.label : ref ?? ''));
    if (title.trim().isEmpty) title = t.programmeMissing;
    final details = <String>[
      if (missing) [t.programmeMissing, if ((ref ?? '').trim().isNotEmpty) ref!.trim()].join(' · '),
      if (!missing && slot.label.trim().isNotEmpty) slot.label.trim(),
      if (slot.manualTargets.isNotEmpty) '${t.programmeManualTarget} · ${slot.manualTargets.length}',
    ];
    return Pressable(
      key: ValueKey('editor-slot-$weekIndex-$weekday-$slotIndex'),
      onTap: () => _openSlotSheet(
        context,
        programmeId: programme.id,
        weekIndex: weekIndex,
        weekday: weekday,
        slotIndex: slotIndex,
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: missing ? gc.warn.withValues(alpha: 0.10) : gc.bgRaised2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(
            slot.isRun ? PhosphorIconsRegular.personSimpleRun : PhosphorIconsRegular.barbell,
            size: 15,
            color: missing ? gc.warn : (slot.isRun ? gc.accent : gc.info),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.text)),
                if (details.isNotEmpty)
                  Text(details.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(10.5, weight: FontWeight.w500, color: missing ? gc.warn : gc.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(PhosphorIconsRegular.pencilSimple, size: 15, color: gc.textTertiary),
        ]),
      ),
    );
  }

  Future<void> _openSlotSheet(
    BuildContext context, {
    required String programmeId,
    required int weekIndex,
    required int weekday,
    int? slotIndex,
  }) =>
      showAppSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _SlotSheet(
          programmeId: programmeId,
          weekIndex: weekIndex,
          weekday: weekday,
          slotIndex: slotIndex,
        ),
      );
}

class _DayPickerSheet extends StatelessWidget {
  const _DayPickerSheet({required this.programmeId, required this.weekIndex});

  final String programmeId;
  final int weekIndex;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final programme = fit.programmeById(programmeId);
    final week = programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length
        ? null
        : programme.weeks[weekIndex];
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      padding: sheetPad(context),
      decoration: sheetDecoration(gc),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Text(t.programmeSelectDay, style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text)),
            const SizedBox(height: 12),
            for (var day = 1; day <= 7; day++) ...[
              Pressable(
                key: ValueKey('editor-add-day-$day'),
                onTap: () => Navigator.of(context).pop(day),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Expanded(
                      child: Text(t.weekday(day),
                          style: AppTheme.f(13.5, weight: FontWeight.w700, color: gc.text)),
                    ),
                    if (week != null && week.slotsOn(day).isNotEmpty)
                      Text(t.programmeSessionsCount(week.slotsOn(day).length),
                          style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textTertiary)),
                    const SizedBox(width: 8),
                    Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
                  ]),
                ),
              ),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({
    required this.programmeId,
    required this.weekIndex,
    required this.weekday,
    this.slotIndex,
  });

  final String programmeId;
  final int weekIndex;
  final int weekday;
  final int? slotIndex;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late final TextEditingController _label;
  bool _pickingSession = false;

  @override
  void initState() {
    super.initState();
    final slot = _slot();
    _label = TextEditingController(text: slot?.label ?? '');
  }

  ProgrammeSlot? _slot() {
    final programme = fit.programmeById(widget.programmeId);
    final index = widget.slotIndex;
    if (programme == null || index == null) return null;
    if (widget.weekIndex < 0 || widget.weekIndex >= programme.weeks.length) return null;
    final slots = programme.weeks[widget.weekIndex].slotsOn(widget.weekday);
    if (index < 0 || index >= slots.length) return null;
    return slots[index];
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _pickRun(String templateId, BuildContext sheetContext) {
    final added = widget.slotIndex == null
        ? fit.addProgrammeSlot(
            widget.programmeId,
            widget.weekIndex,
            widget.weekday,
            ProgrammeSlot.run(templateId),
          )
        : fit.assignProgrammeSlotRunSession(
            widget.programmeId,
            widget.weekIndex,
            widget.weekday,
            widget.slotIndex!,
            templateId,
          );
    if (added) Navigator.of(sheetContext).pop();
  }

  void _pickRoutine(String routineId, BuildContext sheetContext, {bool edit = false}) {
    if (widget.slotIndex == null) {
      fit.addProgrammeSlot(
        widget.programmeId,
        widget.weekIndex,
        widget.weekday,
        ProgrammeSlot.routine(routineId),
      );
    } else {
      fit.assignProgrammeSlotRoutine(
        widget.programmeId,
        widget.weekIndex,
        widget.weekday,
        widget.slotIndex!,
        routineId,
      );
    }
    Navigator.of(sheetContext).pop();
    if (edit) fit.openRoutine(routineId);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: fit,
      builder: (sheetContext, _) {
        final slot = _slot();
        final routine = slot?.isStrength == true ? fit.routineById(slot!.routineId!) : null;
        final template = slot?.isRun == true ? fit.intervalTemplateById(slot!.runSessionId!) : null;
        final missing = slot != null && fit.isProgrammeSlotMissing(slot);
        final programme = fit.programmeById(widget.programmeId);
        final slotCount = programme != null &&
                widget.weekIndex >= 0 &&
                widget.weekIndex < programme.weeks.length
            ? programme.weeks[widget.weekIndex].slotsOn(widget.weekday).length
            : 0;
        final exerciseIds = <String>[
          ...?routine?.exerciseIds,
          ...?slot?.plannedOverrides.keys,
        ];
        final uniqueExercises = <String>[];
        for (final id in exerciseIds) {
          if (!uniqueExercises.contains(id)) uniqueExercises.add(id);
        }
        final picking = slot != null && _pickingSession;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88),
          padding: sheetPad(sheetContext),
          decoration: sheetDecoration(gc),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 14),
                if (picking)
                  Row(children: [
                    RoundAction(
                      key: const ValueKey('editor-session-picker-back'),
                      label: t.back,
                      size: 34,
                      onTap: () => setState(() => _pickingSession = false),
                      child: Icon(PhosphorIconsRegular.caretLeft, size: 15, color: gc.text),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t.programmeChangeSession,
                          style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text)),
                    ),
                  ])
                else
                  Text(slot == null ? t.programmeAddSlot : t.programmeSlotEdit,
                      style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text)),
                const SizedBox(height: 12),
                if (slot != null && !picking) ...[
                  TextField(
                    key: const ValueKey('editor-slot-label'),
                    controller: _label,
                    onChanged: (value) => fit.setProgrammeSlotLabel(
                      widget.programmeId,
                      widget.weekIndex,
                      widget.weekday,
                      widget.slotIndex!,
                      value,
                    ),
                    style: AppTheme.f(13, weight: FontWeight.w600, color: gc.text),
                    decoration: InputDecoration(
                      labelText: t.programmeSlotLabel,
                      hintText: t.programmeSlotLabelHint,
                      labelStyle: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                      hintStyle: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                      filled: true,
                      fillColor: gc.bgRaised,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                  if (missing) ...[
                    const SizedBox(height: 8),
                    Text(
                      () {
                        final ref = slot.isRun ? slot.runSessionId : slot.routineId;
                        return ref == null || ref.trim().isEmpty
                            ? t.programmeMissing
                            : '${t.programmeMissing} · $ref';
                      }(),
                      style: AppTheme.f(12, weight: FontWeight.w600, color: gc.warn),
                    ),
                  ],
                  if (template != null) ...[
                    const SizedBox(height: 8),
                    Text('${t.programmeRunSessions}: ${template.name}',
                        style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary)),
                  ],
                  if (widget.slotIndex != null) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (widget.slotIndex! > 0)
                        _sheetAction(
                          key: ValueKey(
                              'editor-slot-up-${widget.weekIndex}-${widget.weekday}-${widget.slotIndex}'),
                          gc: gc,
                          icon: PhosphorIconsRegular.caretUp,
                          label: t.programmeMoveUp,
                          onTap: () {
                            fit.moveProgrammeSlot(widget.programmeId, widget.weekIndex, widget.weekday,
                                widget.slotIndex!, widget.slotIndex! - 1);
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                      if (widget.slotIndex! < slotCount - 1)
                        _sheetAction(
                          key: ValueKey(
                              'editor-slot-down-${widget.weekIndex}-${widget.weekday}-${widget.slotIndex}'),
                          gc: gc,
                          icon: PhosphorIconsRegular.caretDown,
                          label: t.programmeMoveDown,
                          onTap: () {
                            fit.moveProgrammeSlot(widget.programmeId, widget.weekIndex, widget.weekday,
                                widget.slotIndex!, widget.slotIndex! + 1);
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                      _sheetAction(
                        key: ValueKey(
                            'editor-slot-remove-${widget.weekIndex}-${widget.weekday}-${widget.slotIndex}'),
                        gc: gc,
                        icon: PhosphorIconsRegular.trash,
                        label: t.programmeRemoveSlot,
                        danger: true,
                        onTap: () {
                          fit.removeProgrammeSlot(
                              widget.programmeId, widget.weekIndex, widget.weekday, widget.slotIndex!);
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                    ]),
                  ],
                  if (routine != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Pill(
                        key: const ValueKey('editor-edit-routine'),
                        label: t.programmeEditRoutine,
                        bg: gc.bgRaised2,
                        fg: gc.accent,
                        fontSize: 12,
                        hPad: 12,
                        vPad: 7,
                        onTap: () {
                          final routineId = routine.id;
                          Navigator.of(sheetContext).pop();
                          fit.openRoutine(routineId);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(t.programmeTargets.toUpperCase(),
                        style: AppTheme.f(10.5,
                            weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.2)),
                    const SizedBox(height: 6),
                    for (final exerciseId in uniqueExercises)
                      _targetRow(sheetContext, gc, slot, routine, exerciseId),
                  ],
                  const SizedBox(height: 14),
                  _optionRow(
                    key: const ValueKey('editor-change-session'),
                    gc: gc,
                    icon: PhosphorIconsRegular.arrowsLeftRight,
                    title: t.programmeChangeSession,
                    onTap: () => setState(() => _pickingSession = true),
                  ),
                ],
                if (slot == null || picking) ..._pickerWidgets(sheetContext, gc),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _pickerWidgets(BuildContext sheetContext, GymColors gc) => [
        Text(t.programmeRunSessions.toUpperCase(),
            style: AppTheme.f(10.5,
                weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        for (final entry in fit.intervalTemplates)
          _optionRow(
            key: ValueKey('editor-pick-run-${entry.id}'),
            gc: gc,
            icon: PhosphorIconsRegular.personSimpleRun,
            title: entry.name,
            onTap: () => _pickRun(entry.id, sheetContext),
          ),
        _optionRow(
          key: const ValueKey('editor-open-builder'),
          gc: gc,
          icon: PhosphorIconsRegular.timer,
          title: t.programmeOpenIntervalBuilder,
          onTap: () {
            showIntervalBuilder(
              sheetContext,
              onSaved: (saved) {
                _pickRun(saved.id, sheetContext);
              },
            );
          },
        ),
        const SizedBox(height: 14),
        Text(t.programmeRoutines.toUpperCase(),
            style: AppTheme.f(10.5,
                weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        for (final routine in fit.activeRoutines)
          _optionRow(
            key: ValueKey('editor-pick-routine-${routine.id}'),
            gc: gc,
            icon: PhosphorIconsRegular.barbell,
            title: fit.routineTitle(routine),
            onTap: () => _pickRoutine(routine.id, sheetContext),
          ),
        _optionRow(
          key: const ValueKey('editor-new-routine'),
          gc: gc,
          icon: PhosphorIconsRegular.plus,
          title: t.programmeNewRoutine,
          onTap: () {
            final routineId = fit.createRoutine();
            _pickRoutine(routineId, sheetContext, edit: true);
          },
        ),
      ];

  Widget _sheetAction({
    required Key key,
    required GymColors gc,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool danger = false,
  }) =>
      Pressable(
        key: key,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: danger ? gc.danger.withValues(alpha: 0.12) : gc.bgRaised2,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: danger ? gc.danger : gc.textSecondary),
            const SizedBox(width: 6),
            Text(label,
                style: AppTheme.f(12.5, weight: FontWeight.w700, color: danger ? gc.danger : gc.text)),
          ]),
        ),
      );

  Widget _targetRow(
    BuildContext sheetContext,
    GymColors gc,
    ProgrammeSlot slot,
    Routine routine,
    String exerciseId,
  ) {
    final exercise = fit.exerciseById(exerciseId);
    final name = exercise == null ? exerciseId : t.catalogName(exercise.id, exercise.name);
    final planned = slot.plannedOverrides[exerciseId] ?? routine.plan[exerciseId] ?? const <PlannedSet>[];
    final manual = slot.manualTargets.contains(exerciseId);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.text)),
              const SizedBox(height: 2),
              Text(
                [
                  _plannedSummary(planned, fit.isTimed(exerciseId)),
                  if (manual) t.programmeManualTarget,
                ].where((text) => text.isNotEmpty).join(' · '),
                style: AppTheme.f(11, weight: FontWeight.w500, color: manual ? gc.accent : gc.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Pill(
          key: ValueKey('editor-target-$exerciseId'),
          label: t.programmeEditTarget,
          bg: gc.bgRaised2,
          fg: gc.accent,
          fontSize: 11.5,
          hPad: 10,
          vPad: 6,
          onTap: () => showAppSheet<void>(
            context: sheetContext,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _TargetSheet(
              programmeId: widget.programmeId,
              weekIndex: widget.weekIndex,
              weekday: widget.weekday,
              slotIndex: widget.slotIndex!,
              exerciseId: exerciseId,
            ),
          ),
        ),
      ]),
    );
  }

  String _plannedSummary(List<PlannedSet> plan, bool timed) {
    if (plan.isEmpty) return '';
    final working = plan.where((p) => p.kind != SetKind.warmup).toList();
    final warmups = plan.length - working.length;
    final first = working.isNotEmpty ? working.first : plan.first;
    final count = working.isEmpty ? plan.length : working.length;
    final summary = timed
        ? '$count × ${first.sec ?? 0} s'
        : [
            '$count × ${first.reps ?? 0}',
            if (first.weightKg != null) '${fmt(first.weightKg!)} ${fit.units}',
          ].join(' ');
    return warmups > 0 ? '$summary · ${t.programmeWarmupCount(warmups)}' : summary;
  }

  Widget _optionRow({
    required Key key,
    required GymColors gc,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(icon, size: 16, color: gc.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text)),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
          ]),
        ),
      );
}

class _TargetSheet extends StatefulWidget {
  const _TargetSheet({
    required this.programmeId,
    required this.weekIndex,
    required this.weekday,
    required this.slotIndex,
    required this.exerciseId,
  });

  final String programmeId;
  final int weekIndex;
  final int weekday;
  final int slotIndex;
  final String exerciseId;

  @override
  State<_TargetSheet> createState() => _TargetSheetState();
}

class _TargetSheetState extends State<_TargetSheet> {
  final TextEditingController _sets = TextEditingController();
  final TextEditingController _reps = TextEditingController();
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _seconds = TextEditingController();
  bool _timed = false;
  List<PlannedSet> _warmups = const [];
  bool _variedWorking = false;

  @override
  void initState() {
    super.initState();
    final programme = fit.programmeById(widget.programmeId);
    final slot = programme == null || widget.weekIndex >= programme.weeks.length
        ? null
        : (() {
            final slots = programme.weeks[widget.weekIndex].slotsOn(widget.weekday);
            return widget.slotIndex < slots.length ? slots[widget.slotIndex] : null;
          })();
    final routine = slot?.isStrength == true ? fit.routineById(slot!.routineId!) : null;
    final replacement = slot?.plannedOverrides[widget.exerciseId];
    final base = replacement ?? routine?.plan[widget.exerciseId] ?? const <PlannedSet>[];
    _timed = fit.isTimed(widget.exerciseId);
    _warmups = [
      for (final set in base)
        if (set.kind == SetKind.warmup) set,
    ];
    final working = [
      for (final set in base)
        if (set.kind != SetKind.warmup) set,
    ];
    final firstWorking = working.isNotEmpty ? working.first : null;
    _variedWorking = working.any((set) =>
            set.reps != firstWorking?.reps ||
            set.weightKg != firstWorking?.weightKg ||
            set.sec != firstWorking?.sec ||
            set.kind != SetKind.normal) &&
        (working.length > 1 || working.any((set) => set.kind != SetKind.normal));
    final first = firstWorking ?? (base.isNotEmpty ? base.first : null);
    final routineSets = routine != null ? fit.routineSets(routine, widget.exerciseId) : 3;
    final workingCount = working.isNotEmpty
        ? working.length
        : (base.isNotEmpty ? 1 : routineSets);
    _sets.text = '${workingCount.clamp(1, 12)}';
    _reps.text = '${first?.reps ?? 8}';
    _seconds.text = '${first?.sec ?? 40}';
    if (first?.weightKg != null) _weight.text = _numText(first!.weightKg!);
  }

  String _numText(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    _weight.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _save() {
    final sets = (int.tryParse(_sets.text.trim()) ?? 3).clamp(1, 12);
    final reps = (int.tryParse(_reps.text.trim()) ?? 8).clamp(1, 100);
    final seconds = (int.tryParse(_seconds.text.trim()) ?? 40).clamp(1, 3600);
    final weight = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    final planned = [
      ..._warmups,
      for (var i = 0; i < sets; i++)
        _timed
            ? PlannedSet(sec: seconds)
            : PlannedSet(reps: reps, weightKg: weight == null || weight <= 0 ? null : weight),
    ];
    fit.setProgrammeSlotPlanned(
      widget.programmeId,
      widget.weekIndex,
      widget.weekday,
      widget.slotIndex,
      widget.exerciseId,
      planned,
      manual: true,
    );
    Navigator.of(context).pop();
  }

  void _reset() {
    fit.setProgrammeSlotPlanned(
      widget.programmeId,
      widget.weekIndex,
      widget.weekday,
      widget.slotIndex,
      widget.exerciseId,
      const [],
      manual: false,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final exercise = fit.exerciseById(widget.exerciseId);
    final name = exercise == null ? widget.exerciseId : t.catalogName(exercise.id, exercise.name);
    return Container(
      padding: sheetPad(context).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      decoration: sheetDecoration(gc),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Text('${t.programmeEditTarget} · $name',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(18, weight: FontWeight.w800, color: gc.text)),
            const SizedBox(height: 8),
            if (_warmups.isNotEmpty) ...[
              Text(
                t.programmeWarmupCount(_warmups.length),
                key: const ValueKey('target-warmup-count'),
                style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textSecondary),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              t.programmeWarmupsKept,
              key: const ValueKey('target-working-note'),
              style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35),
            ),
            if (_variedWorking) ...[
              const SizedBox(height: 6),
              Text(
                t.programmeWorkingVaried,
                key: const ValueKey('target-varied-note'),
                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.warn, height: 1.35),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('target-sets'),
              controller: _sets,
              keyboardType: TextInputType.number,
              style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
              decoration: _decoration(gc, t.programmeWorkingSets),
            ),
            const SizedBox(height: 8),
            if (_timed)
              TextField(
                key: const ValueKey('target-seconds'),
                controller: _seconds,
                keyboardType: TextInputType.number,
                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                decoration: _decoration(gc, t.programmeSeconds),
              )
            else ...[
              TextField(
                key: const ValueKey('target-reps'),
                controller: _reps,
                keyboardType: TextInputType.number,
                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                decoration: _decoration(gc, t.repsCol),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('target-weight'),
                controller: _weight,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                decoration: _decoration(gc, '${t.weightLabel} (${fit.units})'),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              key: const ValueKey('target-save'),
              label: t.saveChanges,
              onTap: _save,
            ),
            const SizedBox(height: 10),
            Center(
              child: Pill(
                key: const ValueKey('target-reset'),
                label: t.programmeResetTarget,
                bg: gc.bgRaised2,
                fg: gc.textSecondary,
                fontSize: 12,
                hPad: 12,
                vPad: 7,
                onTap: _reset,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoration(GymColors gc, String label) => InputDecoration(
        labelText: label,
        labelStyle: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
        filled: true,
        fillColor: gc.bgRaised,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      );
}
