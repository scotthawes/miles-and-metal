import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/sheet_page.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../intervals/interval_model.dart';
import '../intervals/interval_names.dart';
import '../model/run_session.dart';
import 'run_start_sheet.dart';

void showIntervalBuilder(BuildContext context, {ValueChanged<IntervalTemplate>? onSaved}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => IntervalBuilderScreen(onSaved: onSaved),
  ));
}

class IntervalBuilderScreen extends StatefulWidget {
  const IntervalBuilderScreen({super.key, this.onSaved});

  final ValueChanged<IntervalTemplate>? onSaved;

  @override
  State<IntervalBuilderScreen> createState() => _IntervalBuilderScreenState();
}

class _IntervalBuilderScreenState extends State<IntervalBuilderScreen> {
  final _name = TextEditingController();
  final _notes = TextEditingController();
  IntervalTemplate? _editing;
  List<IntervalBlock> _blocks = const [];
  RunSessionPurpose? _purpose;
  bool _invalid = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _startNew() {
    setState(() {
      _editing = IntervalTemplate(id: fit.newIntervalTemplateId());
      _blocks = [
        const IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 240)]),
      ];
      _name.text = '';
      _notes.text = '';
      _purpose = null;
      _invalid = false;
    });
  }

  void _edit(IntervalTemplate template) {
    setState(() {
      _editing = template;
      _blocks = [for (final block in template.blocks) IntervalBlock.fromJson(block.toJson())];
      _name.text = template.name;
      _notes.text = template.notes;
      _purpose = template.purpose;
      _invalid = false;
    });
  }

  void _save() {
    final editing = _editing;
    if (editing == null) return;
    final template = IntervalTemplate(
      id: editing.id,
      name: _name.text.trim(),
      sport: editing.sport,
      blocks: _blocks,
      purpose: _purpose,
      notes: _notes.text.trim(),
      source: editing.source,
      licence: editing.licence,
    );
    if (!template.isValid) {
      setState(() => _invalid = true);
      return;
    }
    fit.saveIntervalTemplate(template);
    if (widget.onSaved != null) {
      widget.onSaved!(template);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    setState(() {
      _editing = null;
      _invalid = false;
    });
  }

  void _closeEditor() => setState(() {
        _editing = null;
        _invalid = false;
      });

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: fit,
        builder: (context, _) => SheetPage(
          title: t.intervalTitle,
          onBack: _editing == null ? () => Navigator.of(context).pop() : _closeEditor,
          children: _editing == null ? _list(gc) : _editor(gc),
        ),
      ),
    );
  }

  List<Widget> _list(GymColors gc) => [
        if (fit.intervalTemplates.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(t.intervalEmpty,
                style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary)),
          ),
        for (final template in fit.intervalTemplates) ...[
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _edit(template),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text)),
                    const SizedBox(height: 3),
                    Text(
                        _templateSummary(template),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textTertiary)),
                  ]),
                ),
              ),
              IconButton(
                onPressed: () => _edit(template),
                icon: Icon(PhosphorIconsRegular.pencilSimple, size: 18, color: gc.textSecondary),
              ),
              IconButton(
                onPressed: () => _duplicate(template),
                icon: Icon(PhosphorIconsRegular.copy, size: 18, color: gc.textSecondary),
              ),
              IconButton(
                onPressed: () => fit.deleteIntervalTemplate(template.id),
                icon: Icon(PhosphorIconsRegular.trash, size: 18, color: gc.textSecondary),
              ),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        PrimaryButton(label: t.intervalNew, onTap: _startNew),
      ];

  List<Widget> _editor(GymColors gc) => [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(16)),
          child: TextField(
            key: const Key('interval-name'),
            controller: _name,
            onChanged: (_) => setState(() => _invalid = false),
            textCapitalization: TextCapitalization.sentences,
            style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: t.nameLabel,
              hintStyle: AppTheme.f(15, weight: FontWeight.w500, color: gc.textTertiary),
            ),
          ),
        ),
        if (_invalid) ...[
          const SizedBox(height: 6),
          Text(t.intervalInvalid, style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.warn)),
        ],
        const SizedBox(height: 14),
        Text(t.runPurpose.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final purpose in RunSessionPurpose.values)
            Pill(
              label: runSessionPurposeName(purpose),
              bg: _purpose == purpose ? gc.emberSoft : gc.bgRaised,
              fg: _purpose == purpose ? gc.text : gc.textSecondary,
              fontSize: 11,
              hPad: 10,
              vPad: 6,
              onTap: () => setState(() => _purpose = _purpose == purpose ? null : purpose),
            ),
        ]),
        const SizedBox(height: 14),
        Text(t.notes.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(16)),
          child: TextField(
            key: const Key('interval-notes'),
            controller: _notes,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: t.notePlaceholder,
              hintStyle: AppTheme.f(14, weight: FontWeight.w500, color: gc.textTertiary),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < _blocks.length; i++) ...[
          _block(gc, i),
          const SizedBox(height: 10),
        ],
        GhostButton(
          label: t.intervalAddBlock,
          icon: PhosphorIconsRegular.plus,
          onTap: () => setState(() => _blocks = [
                ..._blocks,
                const IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 60)]),
              ]),
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: t.save, onTap: _save),
        const SizedBox(height: 10),
        GhostButton(label: t.runStart, icon: PhosphorIconsRegular.playCircle, onTap: _saveAndStart),
      ];

  void _duplicate(IntervalTemplate template) {
    setState(() {
      _editing = IntervalTemplate(
        id: fit.newIntervalTemplateId(),
        name: template.name,
        sport: template.sport,
        blocks: [for (final block in template.blocks) IntervalBlock.fromJson(block.toJson())],
        purpose: template.purpose,
        notes: template.notes,
        source: template.source,
        licence: template.licence,
      );
      _blocks = [for (final block in _editing!.blocks) IntervalBlock.fromJson(block.toJson())];
      _name.text = template.name;
      _notes.text = template.notes;
      _purpose = template.purpose;
      _invalid = false;
    });
  }

  void _saveAndStart() {
    final editing = _editing;
    if (editing == null) return;
    final template = IntervalTemplate(
      id: editing.id,
      name: _name.text.trim(),
      sport: editing.sport,
      blocks: _blocks,
      purpose: _purpose,
      notes: _notes.text.trim(),
      source: editing.source,
      licence: editing.licence,
    );
    if (!template.isValid) {
      setState(() => _invalid = true);
      return;
    }
    fit.saveIntervalTemplate(template);
    RunSetup.sport = template.sport == 'ride' ? RunSport.ride : RunSport.run;
    RunSetup.type = RunType.free;
    RunSetup.autoPause = false;
    RunSetup.treadmill = false;
    RunSetup.interval = template;
    RunSetup.checkpoint = null;
    RunSetup.programmeSlot = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    fit.pushRoute('run');
  }

  Widget _block(GymColors gc, int index) {
    final block = _blocks[index];
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('${t.intervalRepeat} ${block.repeat}',
              style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary)),
          const SizedBox(width: 8),
          _arrow(gc, PhosphorIconsRegular.minus, () {
            if (block.repeat <= 1) return;
            _replaceBlock(index, block.copyWith(repeat: block.repeat - 1));
          }),
          _arrow(gc, PhosphorIconsRegular.plus, () {
            if (block.repeat >= 50) return;
            _replaceBlock(index, block.copyWith(repeat: block.repeat + 1));
          }),
          const Spacer(),
          _arrow(gc, PhosphorIconsRegular.arrowUp, index == 0 ? null : () => _moveBlock(index, index - 1)),
          _arrow(gc, PhosphorIconsRegular.arrowDown,
              index == _blocks.length - 1 ? null : () => _moveBlock(index, index + 1)),
          _arrow(gc, PhosphorIconsRegular.trash, () => setState(() {
                _blocks = [..._blocks]..removeAt(index);
              })),
        ]),
        const SizedBox(height: 8),
        for (var s = 0; s < block.steps.length; s++) ...[
          _step(gc, index, s, block.steps[s]),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GhostButton(
            label: t.intervalAddStep,
            icon: PhosphorIconsRegular.plus,
            onTap: () => _replaceBlock(
              index,
              block.copyWith(steps: [
                ...block.steps,
                const IntervalStep(kind: IntervalKind.work, seconds: 60),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _step(GymColors gc, int blockIndex, int stepIndex, IntervalStep step) {
    final block = _blocks[blockIndex];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final kind in IntervalKind.values)
                Pill(
                  label: intervalKindName(kind),
                  bg: step.kind == kind ? gc.emberSoft : gc.bgRaised,
                  fg: step.kind == kind ? gc.text : gc.textSecondary,
                  fontSize: 11,
                  hPad: 10,
                  vPad: 6,
                  onTap: () => _replaceStep(blockIndex, stepIndex, step.copyWith(kind: kind)),
                ),
            ]),
          ),
          _arrow(gc, PhosphorIconsRegular.arrowUp,
              stepIndex == 0 ? null : () => _moveStep(blockIndex, stepIndex, stepIndex - 1)),
          _arrow(gc, PhosphorIconsRegular.arrowDown,
              stepIndex == block.steps.length - 1 ? null : () => _moveStep(blockIndex, stepIndex, stepIndex + 1)),
          _arrow(gc, PhosphorIconsRegular.trash, () {
            final steps = [...block.steps]..removeAt(stepIndex);
            _replaceBlock(blockIndex, block.copyWith(steps: steps));
          }),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Pill(
            label: t.duration,
            bg: step.byDistance ? gc.bgRaised : gc.emberSoft,
            fg: step.byDistance ? gc.textSecondary : gc.text,
            fontSize: 11,
            hPad: 10,
            vPad: 6,
            onTap: () => _replaceStep(
              blockIndex,
              stepIndex,
              IntervalStep(kind: step.kind, seconds: step.seconds ?? 60, zone: step.zone, target: step.target),
            ),
          ),
          const SizedBox(width: 6),
          Pill(
            label: t.runDistance,
            bg: step.byDistance ? gc.emberSoft : gc.bgRaised,
            fg: step.byDistance ? gc.text : gc.textSecondary,
            fontSize: 11,
            hPad: 10,
            vPad: 6,
            onTap: () => _replaceStep(
              blockIndex,
              stepIndex,
              IntervalStep(kind: step.kind, meters: step.meters ?? 400, zone: step.zone, target: step.target),
            ),
          ),
          const Spacer(),
          _arrow(gc, PhosphorIconsRegular.minus, () => _bumpStep(blockIndex, stepIndex, step, -1)),
          SizedBox(
            width: 70,
            child: Text(
              step.byDistance ? '${step.meters} ${t.runM}' : clockLabel(step.seconds ?? 0),
              textAlign: TextAlign.center,
              style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
            ),
          ),
          _arrow(gc, PhosphorIconsRegular.plus, () => _bumpStep(blockIndex, stepIndex, step, 1)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var zone = 1; zone <= 5; zone++)
            Pill(
              label: t.hrZoneShort(zone),
              bg: step.zone == zone ? gc.emberSoft : gc.bgRaised,
              fg: step.zone == zone ? gc.text : gc.textSecondary,
              fontSize: 11,
              hPad: 9,
              vPad: 5,
              onTap: () => _replaceStep(
                blockIndex,
                stepIndex,
                step.copyWith(zone: step.zone == zone ? null : zone),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Text(t.sessionTarget.toUpperCase(),
            style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.1)),
        const SizedBox(height: 5),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(
            label: t.runTargetNone,
            bg: step.target == null || step.target!.isEmpty ? gc.emberSoft : gc.bgRaised,
            fg: step.target == null || step.target!.isEmpty ? gc.text : gc.textSecondary,
            fontSize: 11,
            hPad: 9,
            vPad: 5,
            onTap: () => _replaceStep(blockIndex, stepIndex, step.copyWith(clearTarget: true)),
          ),
          for (final pace in RacePace.values)
            Pill(
              label: racePaceName(pace),
              bg: step.target?.racePace == pace ? gc.emberSoft : gc.bgRaised,
              fg: step.target?.racePace == pace ? gc.text : gc.textSecondary,
              fontSize: 11,
              hPad: 9,
              vPad: 5,
              onTap: () => _setTarget(
                blockIndex,
                stepIndex,
                step,
                step.target?.racePace == pace ? null : StepTarget(racePace: pace),
              ),
            ),
          Pill(
            label: t.runTargetPace,
            bg: step.target?.hasPace == true ? gc.emberSoft : gc.bgRaised,
            fg: step.target?.hasPace == true ? gc.text : gc.textSecondary,
            fontSize: 11,
            hPad: 9,
            vPad: 5,
            onTap: () => _editPaceTarget(blockIndex, stepIndex, step),
          ),
          Pill(
            label: t.runTargetEffort,
            bg: (step.target?.effort?.trim().isNotEmpty ?? false) ? gc.emberSoft : gc.bgRaised,
            fg: (step.target?.effort?.trim().isNotEmpty ?? false) ? gc.text : gc.textSecondary,
            fontSize: 11,
            hPad: 9,
            vPad: 5,
            onTap: () => _editEffortTarget(blockIndex, stepIndex, step),
          ),
        ]),
      ]),
    );
  }

  String _templateSummary(IntervalTemplate template) {
    final parts = <String>[
      if (template.purpose != null) runSessionPurposeName(template.purpose!),
      '${t.intervalStep(template.steps.length)} · ${template.plannedSec > 0 ? clockLabel(template.plannedSec) : '${template.steps.fold<int>(0, (sum, step) => sum + (step.meters ?? 0))} ${t.runM}'}',
      if (templateTargetSummary(template).isNotEmpty) templateTargetSummary(template),
    ];
    return parts.join(' · ');
  }

  void _setTarget(int blockIndex, int stepIndex, IntervalStep step, StepTarget? target) {
    _replaceStep(
      blockIndex,
      stepIndex,
      target == null ? step.copyWith(clearTarget: true) : step.copyWith(target: target),
    );
  }

  Future<void> _editPaceTarget(int blockIndex, int stepIndex, IntervalStep step) async {
    final target = step.target;
    final initial = target?.hasPace == true
        ? _paceRangeInput(target!)
        : '';
    final text = await askText(context, title: t.runTargetPace, initial: initial);
    final parsed = _parsePaceRange(text ?? '');
    if (parsed == null) return;
    _setTarget(
      blockIndex,
      stepIndex,
      step,
      StepTarget(paceLowSec: parsed.$1, paceHighSec: parsed.$2),
    );
  }

  Future<void> _editEffortTarget(int blockIndex, int stepIndex, IntervalStep step) async {
    final text = await askText(
      context,
      title: t.runTargetEffort,
      initial: step.target?.effort ?? '',
    );
    final effort = text?.trim() ?? '';
    if (effort.isEmpty) return;
    _setTarget(blockIndex, stepIndex, step, StepTarget(effort: effort));
  }

  String _paceRangeInput(StepTarget target) {
    final low = target.paceLowSec ?? target.paceHighSec!;
    final high = target.paceHighSec ?? low;
    final a = paceSecLabel(low);
    final b = paceSecLabel(high);
    return a == b ? a : '$a–$b';
  }

  (int, int)? _parsePaceRange(String raw) {
    final matches = RegExp(r'(\d+)\s*[:.\s]\s*(\d{1,2})').allMatches(raw).toList();
    if (matches.isEmpty) return null;
    final values = [
      for (final m in matches.take(2))
        int.tryParse(m.group(1)!)! * 60 + int.parse(m.group(2)!),
    ];
    if (values.any((v) => v < 120 || v > 1800)) return null;
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    return (low, high);
  }

  void _bumpStep(int blockIndex, int stepIndex, IntervalStep step, int direction) {
    if (step.byDistance) {
      final meters = ((step.meters ?? 400) + direction * 100).clamp(100, 100000);
      _replaceStep(blockIndex, stepIndex, step.copyWith(meters: meters));
    } else {
      final seconds = ((step.seconds ?? 60) + direction * 30).clamp(30, 24 * 3600);
      _replaceStep(blockIndex, stepIndex, step.copyWith(seconds: seconds));
    }
  }

  void _replaceStep(int blockIndex, int stepIndex, IntervalStep step) {
    final block = _blocks[blockIndex];
    final steps = [...block.steps]..[stepIndex] = step;
    _replaceBlock(blockIndex, block.copyWith(steps: steps));
  }

  void _replaceBlock(int index, IntervalBlock block) =>
      setState(() => _blocks = [..._blocks]..[index] = block);

  void _moveBlock(int from, int to) => setState(() {
        final blocks = [..._blocks];
        final block = blocks.removeAt(from);
        blocks.insert(to, block);
        _blocks = blocks;
      });

  void _moveStep(int blockIndex, int from, int to) {
    final block = _blocks[blockIndex];
    final steps = [...block.steps];
    final step = steps.removeAt(from);
    steps.insert(to, step);
    _replaceBlock(blockIndex, block.copyWith(steps: steps));
  }

  Widget _arrow(GymColors gc, IconData icon, VoidCallback? onTap) => IconButton(
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 17, color: onTap == null ? gc.textTertiary.withValues(alpha: 0.4) : gc.textSecondary),
      );
}
