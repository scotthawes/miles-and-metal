import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../runs/programmes/programme_model.dart';
import '../runs/ui/programme_slot_card.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/entrance.dart';
import '../widgets/ui_kit.dart';
import 'plan_import_sheet.dart';

class ProgrammeScreen extends StatefulWidget {
  const ProgrammeScreen({super.key});

  @override
  State<ProgrammeScreen> createState() => _ProgrammeScreenState();
}

class _ProgrammeScreenState extends State<ProgrammeScreen> {
  String? _selectedId;
  int? _weekOverride;

  Programme? _selectedProgramme() {
    final id = _selectedId;
    if (id != null) {
      final found = fit.programmeById(id);
      if (found != null) return found;
    }
    final active = fit.activeProgramme;
    if (active != null) return active;
    return fit.programmes.isEmpty ? null : fit.programmes.first;
  }

  void _stepWeek(Programme programme, int delta) {
    final current = _weekOverride ?? fit.programmeCurrentWeekIndex(programme);
    final next = (current + delta).clamp(0, programme.weeks.length - 1);
    setState(() => _weekOverride = next);
  }

  @override
  Widget build(BuildContext context) {
    return RiseScope(
      id: 'programmes',
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: fit,
          builder: (context, _) {
            final gc = context.gc;
            final selected = _selectedProgramme();
            return SingleChildScrollView(
              key: const PageStorageKey('programmes'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: riseAll([
                  ScreenHeader(
                    title: t.programmesTitle,
                    onBack: () => fit.popRoute(fallback: 'routines'),
                    actions: [
                      Semantics(
                        button: true,
                        label: t.importRoutines,
                        child: RoundAction(
                          onTap: () => showPlanImportSheet(context),
                          child: Icon(PhosphorIconsRegular.downloadSimple, size: 17, color: gc.text),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (fit.programmes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 42),
                      child: Column(
                        children: [
                          Icon(PhosphorIconsRegular.calendarDots, size: 34, color: gc.textTertiary),
                          const SizedBox(height: 14),
                          Text(
                            t.programmeEmpty,
                            textAlign: TextAlign.center,
                            style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textSecondary),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _picker(gc, selected),
                    const SizedBox(height: 16),
                    if (selected != null) _detail(context, gc, selected),
                  ],
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _picker(GymColors gc, Programme? selected) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final programme in fit.programmes)
            Pill(
              key: ValueKey('programme-pick-${programme.id}'),
              label: programme.name,
              bg: programme.id == selected?.id ? gc.ember : gc.bgRaised,
              fg: programme.id == selected?.id ? gc.onEmber : gc.textSecondary,
              fontSize: 12,
              hPad: 12,
              vPad: 7,
              onTap: () {
                setState(() {
                  _selectedId = programme.id;
                  _weekOverride = null;
                });
                fit.setActiveProgramme(programme.id);
              },
            ),
        ],
      );

  Widget _detail(BuildContext context, GymColors gc, Programme programme) {
    final now = DateTime.now();
    final currentWeek = fit.programmeCurrentWeekIndex(programme, now: now);
    final weekIndex = (programme.weeks.isEmpty ? 0 : (_weekOverride ?? currentWeek))
        .clamp(0, programme.weeks.isEmpty ? 0 : programme.weeks.length - 1);
    final isActive = fit.activeProgrammeId == programme.id;
    final phases = [
      for (final week in programme.weeks)
        if (week.phase.trim().isNotEmpty) week.phase.trim(),
    ];
    final sourceLine = [
      if ((programme.source ?? '').trim().isNotEmpty) programme.source!.trim(),
      if ((programme.licence ?? '').trim().isNotEmpty) programme.licence!.trim(),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          radius: 24,
          borderColor: Colors.transparent,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(programme.name,
                            style: AppTheme.f(20, weight: FontWeight.w800, color: gc.text, height: 1.15)),
                        const SizedBox(height: 4),
                        Text(
                          [
                            t.programmeWeekCount(programme.weeks.length),
                            if (phases.isNotEmpty) phases.join(' → '),
                          ].join(' · '),
                          style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (isActive)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: gc.sageSoft, borderRadius: BorderRadius.circular(100)),
                      child: Text(t.actActive.toUpperCase(),
                          style: AppTheme.f(10, weight: FontWeight.w800, color: gc.sage, letterSpacing: 0.8)),
                    )
                  else
                    Pill(
                      key: const ValueKey('programme-activate'),
                      label: t.programmeActivate,
                      bg: gc.emberSoft,
                      fg: gc.text,
                      fontSize: 11.5,
                      hPad: 11,
                      vPad: 6,
                      onTap: () {
                        setState(() => _selectedId = programme.id);
                        fit.setActiveProgramme(programme.id);
                      },
                    ),
                ],
              ),
              if (programme.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(programme.notes.trim(),
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
              ],
              if (sourceLine.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(sourceLine, style: AppTheme.f(11, weight: FontWeight.w500, color: gc.textTertiary)),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (programme.startDate != null)
                    Expanded(
                      child: Row(children: [
                        Icon(PhosphorIconsRegular.calendarBlank, size: 14, color: gc.textTertiary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            t.programmeStartDate(t.longDate(programme.startDate!)),
                            style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary),
                          ),
                        ),
                      ]),
                    )
                  else
                    const Spacer(),
                  Pill(
                    key: const ValueKey('programme-start-today'),
                    label: t.programmeStartToday,
                    bg: gc.bgRaised2,
                    fg: gc.textSecondary,
                    fontSize: 11.5,
                    hPad: 11,
                    vPad: 6,
                    onTap: () {
                      setState(() => _weekOverride = null);
                      fit.setProgrammeStartDate(programme.id, DateTime.now());
                    },
                  ),
                ],
              ),
              if (programme.weeks.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(18)),
                  child: Row(
                    children: [
                      Opacity(
                        opacity: weekIndex > 0 ? 1 : 0.3,
                        child: IgnorePointer(
                          ignoring: weekIndex == 0,
                          child: RoundAction(
                            key: const ValueKey('programme-week-prev'),
                            label: t.programmePrevWeek,
                            size: 34,
                            onTap: () => _stepWeek(programme, -1),
                            child: Icon(PhosphorIconsRegular.caretLeft, size: 15, color: gc.text),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(t.programmeWeek(weekIndex + 1),
                                style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text)),
                            if (programme.weeks[weekIndex].phase.trim().isNotEmpty)
                              Text(
                                programme.weeks[weekIndex].phase.trim().toUpperCase(),
                                style: AppTheme.f(10, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.1),
                              ),
                          ],
                        ),
                      ),
                      Opacity(
                        opacity: weekIndex < programme.weeks.length - 1 ? 1 : 0.3,
                        child: IgnorePointer(
                          ignoring: weekIndex >= programme.weeks.length - 1,
                          child: RoundAction(
                            key: const ValueKey('programme-week-next'),
                            label: t.programmeNextWeek,
                            size: 34,
                            onTap: () => _stepWeek(programme, 1),
                            child: Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.text),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (programme.weeks.isNotEmpty) ...[
          const SizedBox(height: 8),
          _weekDays(gc, programme, weekIndex, currentWeek, now),
        ],
      ],
    );
  }

  Widget _weekDays(GymColors gc, Programme programme, int weekIndex, int currentWeek, DateTime now) {
    final week = programme.weeks[weekIndex];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var weekday = 1; weekday <= 7; weekday++) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            child: Row(
              children: [
                Text(
                  t.weekday(weekday).toUpperCase(),
                  style: AppTheme.f(10.5,
                      weight: FontWeight.w700,
                      color: weekIndex == currentWeek && weekday == now.weekday ? gc.accent : gc.textTertiary,
                      letterSpacing: 1.3),
                ),
                if (weekIndex == currentWeek && weekday == now.weekday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(100)),
                    child: Text(t.today,
                        style: AppTheme.f(9.5, weight: FontWeight.w800, color: gc.accent, letterSpacing: 0.8)),
                  ),
                ],
              ],
            ),
          ),
          if (week.slotsOn(weekday).isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(t.restDayShort,
                  style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textTertiary)),
            )
          else
            for (var i = 0; i < week.slotsOn(weekday).length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              ProgrammeSlotCard(
                programme: programme,
                weekIndex: weekIndex,
                weekday: weekday,
                slotIndex: i,
                slot: week.slotsOn(weekday)[i],
              ),
            ],
        ],
      ],
    );
  }
}
