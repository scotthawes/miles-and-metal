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
    final file = File('${dir.path}/gymmane-programme-${slug.isEmpty ? 'plan' : slug}.json');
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

  void _structuralChange(bool changed) {
    if (!changed) return;
    setState(_resetPhaseControllers);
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
            return SingleChildScrollView(
              key: const PageStorageKey('programme-edit'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: riseAll([
                  ScreenHeader(
                    title: t.programmeEditTitle,
                    onBack: fit.closeProgrammeEditor,
                    titleSize: 22,
                    actions: [
                      Semantics(
                        button: true,
                        label: t.share,
                        child: RoundAction(
                          key: const ValueKey('editor-share'),
                          onTap: () => shareProgrammePack(programme),
                          child: Icon(PhosphorIconsRegular.shareNetwork, size: 17, color: gc.text),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _settingsCard(context, gc, programme, active),
                  const SizedBox(height: 18),
                  for (var i = 0; i < programme.weeks.length; i++) ...[
                    _weekCard(context, gc, programme, i),
                    const SizedBox(height: 12),
                  ],
                  if (!programme.isMyWeeklyPlan) ...[
                    const SizedBox(height: 4),
                    GhostButton(
                      key: const ValueKey('editor-week-add'),
                      label: t.programmeAddWeek,
                      icon: PhosphorIconsRegular.plus,
                      onTap: () {
                        final phase = programme.weeks.isEmpty ? 'Base' : programme.weeks.last.phase;
                        _structuralChange(fit.addProgrammeWeek(programme.id, phase: phase));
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

  Widget _settingsCard(BuildContext context, GymColors gc, Programme programme, bool active) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(
                programme.isMyWeeklyPlan ? t.programmeEditTitle : (programme.name.isEmpty ? t.programmeNewName : programme.name),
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
          ],
          if (!programme.isMyWeeklyPlan) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Pill(
                key: const ValueKey('editor-delete'),
                label: t.delete,
                bg: gc.danger.withValues(alpha: 0.14),
                fg: gc.danger,
                fontSize: 12,
                hPad: 12,
                vPad: 6,
                onTap: () => _deleteProgramme(programme),
              ),
            ),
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

  Widget _weekCard(BuildContext context, GymColors gc, Programme programme, int weekIndex) {
    final week = programme.weeks[weekIndex];
    final canDeleteWeek = !programme.isMyWeeklyPlan && programme.weeks.length > 1;
    return Container(
      key: ValueKey('editor-week-$weekIndex'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(t.programmeWeek(weekIndex + 1),
                style: AppTheme.f(15, weight: FontWeight.w800, color: gc.text)),
            const SizedBox(width: 10),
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
              const SizedBox(width: 6),
              RoundAction(
                key: ValueKey('editor-week-duplicate-$weekIndex'),
                label: t.programmeDuplicateWeek,
                size: 32,
                onTap: () {
                  _structuralChange(fit.duplicateProgrammeWeek(programme.id, weekIndex));
                },
                child: Icon(PhosphorIconsRegular.copySimple, size: 14, color: gc.textSecondary),
              ),
              if (canDeleteWeek) ...[
                const SizedBox(width: 6),
                RoundAction(
                  key: ValueKey('editor-week-delete-$weekIndex'),
                  label: t.programmeDeleteWeek,
                  size: 32,
                  onTap: () {
                    _structuralChange(fit.deleteProgrammeWeek(programme.id, weekIndex));
                  },
                  child: Icon(PhosphorIconsRegular.trash, size: 14, color: gc.danger),
                ),
              ],
            ],
          ]),
          const SizedBox(height: 8),
          for (var weekday = 1; weekday <= 7; weekday++) ...[
            _dayBlock(context, gc, programme, weekIndex, weekday, week.slotsOn(weekday)),
            if (weekday < 7) const SizedBox(height: 6),
          ],
        ],
      ),
    );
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
        Row(children: [
          Text(t.weekday(weekday).toUpperCase(),
              style: AppTheme.f(10, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.1)),
          const SizedBox(width: 8),
          if (slots.isEmpty)
            Expanded(
              child: Text(t.restDayShort,
                  style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary)),
            )
          else
            const Spacer(),
          RoundAction(
            key: ValueKey('editor-add-slot-$weekIndex-$weekday'),
            label: t.programmeAddSlot,
            size: 28,
            onTap: () => _openSlotSheet(
              context,
              programmeId: programme.id,
              weekIndex: weekIndex,
              weekday: weekday,
            ),
            child: Icon(PhosphorIconsRegular.plus, size: 13, color: gc.textSecondary),
          ),
        ]),
        for (var i = 0; i < slots.length; i++) ...[
          const SizedBox(height: 5),
          _slotRow(context, gc, programme, weekIndex, weekday, i, slots[i], slots.length),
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
    int count,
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
    return Container(
      key: ValueKey('editor-slot-$weekIndex-$weekday-$slotIndex'),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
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
        if (slotIndex > 0)
          RoundAction(
            key: ValueKey('editor-slot-up-$weekIndex-$weekday-$slotIndex'),
            label: t.back,
            size: 28,
            onTap: () => fit.moveProgrammeSlot(
                programme.id, weekIndex, weekday, slotIndex, slotIndex - 1),
            child: Icon(PhosphorIconsRegular.caretUp, size: 13, color: gc.textSecondary),
          ),
        if (slotIndex < count - 1)
          RoundAction(
            key: ValueKey('editor-slot-down-$weekIndex-$weekday-$slotIndex'),
            label: t.next,
            size: 28,
            onTap: () => fit.moveProgrammeSlot(
                programme.id, weekIndex, weekday, slotIndex, slotIndex + 1),
            child: Icon(PhosphorIconsRegular.caretDown, size: 13, color: gc.textSecondary),
          ),
        RoundAction(
          key: ValueKey('editor-slot-edit-$weekIndex-$weekday-$slotIndex'),
          label: t.programmeSlotEdit,
          size: 28,
          onTap: () => _openSlotSheet(
            context,
            programmeId: programme.id,
            weekIndex: weekIndex,
            weekday: weekday,
            slotIndex: slotIndex,
          ),
          child: Icon(PhosphorIconsRegular.pencilSimple, size: 13, color: gc.textSecondary),
        ),
        RoundAction(
          key: ValueKey('editor-slot-remove-$weekIndex-$weekday-$slotIndex'),
          label: t.delete,
          size: 28,
          onTap: () => fit.removeProgrammeSlot(programme.id, weekIndex, weekday, slotIndex),
          child: Icon(PhosphorIconsRegular.trash, size: 13, color: gc.danger),
        ),
      ]),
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
        final exerciseIds = <String>[
          ...?routine?.exerciseIds,
          ...?slot?.plannedOverrides.keys,
        ];
        final uniqueExercises = <String>[];
        for (final id in exerciseIds) {
          if (!uniqueExercises.contains(id)) uniqueExercises.add(id);
        }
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
                Text(slot == null ? t.programmeAddSlot : t.programmeSlotEdit,
                    style: AppTheme.f(19, weight: FontWeight.w800, color: gc.text)),
                const SizedBox(height: 12),
                if (slot != null) ...[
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
                ],
                const SizedBox(height: 16),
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
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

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
    final first = working.isNotEmpty ? working.first : plan.first;
    if (timed) return '${plan.length} × ${first.sec ?? 0} s';
    final weight = first.weightKg;
    return [
      '${plan.length} × ${first.reps ?? 0}',
      if (weight != null) '${fmt(weight)} ${fit.units}',
    ].join(' ');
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
    final working = base.where((p) => p.kind != SetKind.warmup).toList();
    final first = working.isNotEmpty ? working.first : (base.isNotEmpty ? base.first : null);
    final setCount = base.isNotEmpty
        ? base.length
        : (routine != null ? fit.routineSets(routine, widget.exerciseId) : 3);
    _sets.text = '$setCount';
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
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('target-sets'),
              controller: _sets,
              keyboardType: TextInputType.number,
              style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
              decoration: _decoration(gc, t.progSets),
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
