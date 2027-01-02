import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../runs/intervals/interval_names.dart';
import '../runs/programmes/programme_catalogue.dart';
import '../runs/programmes/programme_model.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/entrance.dart';
import '../widgets/liquid_notch.dart';
import '../widgets/ui_kit.dart';
import 'plan_import_sheet.dart';
import 'programme_wizard_sheet.dart';

enum _ProgrammeMenuAction { switchPlan, newBlank, importPack, finishPlan }

enum _BrowseMode { start, change }

class ProgrammeScreen extends StatefulWidget {
  const ProgrammeScreen({super.key});

  @override
  State<ProgrammeScreen> createState() => _ProgrammeScreenState();
}

class _ProgrammeScreenState extends State<ProgrammeScreen> {
  bool _browsing = false;
  _BrowseMode _browseMode = _BrowseMode.start;
  bool _showAllFamilies = false;
  late ProgrammeGoalType _goalFilter;
  RunDistanceGoal _runGoalFilter = RunDistanceGoal.generalBase;

  @override
  void initState() {
    super.initState();
    _goalFilter = ProgrammeCatalogue.suggestGoalForProfile(
      disciplines: fit.disciplines,
      aim: fit.aim,
    );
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
            final active = fit.activeProgramme;
            final finished = active != null && fit.programmeIsFinished(active);
            return SingleChildScrollView(
              key: const PageStorageKey('programmes'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _browsing
                    ? riseAll(_browseView(context, gc, active))
                    : riseAll(_rootView(context, gc, active, finished)),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _rootView(BuildContext context, GymColors gc, Programme? active, bool finished) => [
        ScreenHeader(
          title: t.programmesTitle,
          onBack: () => fit.popRoute(fallback: 'routines'),
          actions: [
            if (!finished)
              Semantics(
                button: true,
                label: t.moreOptions,
                child: RoundAction(
                  key: const ValueKey('programme-overflow'),
                  onTap: () => _showOverflow(context, gc, active),
                  child: Icon(PhosphorIconsBold.dotsThree, size: 18, color: gc.text),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (active == null)
          ..._startView(context, gc)
        else if (finished)
          ..._completeView(context, gc, active)
        else
          ..._activeView(context, gc, active),
      ];

  List<Widget> _activeView(BuildContext context, GymColors gc, Programme programme) {
    final now = DateTime.now();
    final currentWeek = fit.programmeCurrentWeekIndex(programme, now: now);
    final week = programme.weeks.isEmpty ? null : programme.weeks[currentWeek];
    final family = ProgrammeCatalogue.byId(programme.familyId);
    final metaParts = <String>[
      if (programme.isMyWeeklyPlan) t.programmeRepeating else ...[
        if (family != null) family.name,
        if (programme.weeks.isNotEmpty) t.programmeWeekOf(currentWeek + 1, programme.weeks.length),
        if (week != null && week.phase.trim().isNotEmpty) week.phase.trim(),
      ],
    ];
    final weekTarget = programme.weeks.isEmpty ? null : fit.programmeWeekTargetKm(programme, currentWeek);
    final eventDate = programme.eventDate;
    final runAdaptation = fit.latestProgrammeRunAdaptation(programme.id);
    final liftAdaptationWeek = fit.latestProgrammeLiftAdaptationWeek(programme.id);
    final day = fit.activeProgrammeForDay(now);
    final todaySlots = day == null || day.programme.id != programme.id || day.weekIndex >= programme.weeks.length
        ? const <ProgrammeSlot>[]
        : programme.weeks[day.weekIndex].slotsOn(now.weekday);
    final startsLater = programme.startDate != null && now.isBefore(programme.startDate!);

    return [
      SoftCard(
        key: const ValueKey('programme-active-card'),
        radius: 26,
        borderColor: Colors.transparent,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.programmeActivePlan.toUpperCase(),
                    style: AppTheme.f(10.5,
                        weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.3),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: gc.sageSoft, borderRadius: BorderRadius.circular(100)),
                  child: Text(t.actActive.toUpperCase(),
                      style: AppTheme.f(9.5,
                          weight: FontWeight.w800, color: gc.sage, letterSpacing: 0.8)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(programme.name,
                style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text, height: 1.15)),
            if (metaParts.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(metaParts.join(' · '),
                  style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary, height: 1.35)),
            ],
            if (eventDate != null) ...[
              const SizedBox(height: 10),
              _eventNote(gc, now, eventDate),
            ],
            if (weekTarget != null) ...[
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('programme-week-target'),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Icon(PhosphorIconsRegular.personSimpleRun, size: 14, color: gc.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${fit.activeProgrammeRunDoneKm(now: now).toStringAsFixed(1)} / ${weekTarget.toStringAsFixed(1)} ${t.runKm}',
                          style: AppTheme.f(13, weight: FontWeight.w800, color: gc.text),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: weekTarget <= 0
                            ? 0
                            : (fit.activeProgrammeRunDoneKm(now: now) / weekTarget).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: gc.bgRaised,
                        valueColor: AlwaysStoppedAnimation<Color>(gc.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (runAdaptation != null || liftAdaptationWeek != null) ...[
              const SizedBox(height: 10),
              _adaptationNote(gc, runAdaptation, liftAdaptationWeek),
            ],
            const SizedBox(height: 14),
            _todayRow(gc, now, startsLater: startsLater, slots: todaySlots, startDate: programme.startDate),
            const SizedBox(height: 12),
            Pressable(
              key: const ValueKey('programme-view-schedule'),
              onTap: () => fit.openProgrammeEditor(programme.id),
              child: Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: gc.border.withValues(alpha: 0.7))),
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      programme.isMyWeeklyPlan ? t.programmeEditWeeklyPlan : t.programmeViewSchedule,
                      style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.text),
                    ),
                  ),
                  Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
                ]),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _eventNote(GymColors gc, DateTime now, DateTime eventDate) {
    final today = DateTime(now.year, now.month, now.day);
    final days = daysBetween(today, eventDate);
    final String countdown;
    if (days < 0) {
      countdown = t.programmeEventPassed;
    } else {
      final weeks = (days / 7).ceil();
      countdown = t.programmeEventCountdown(weeks < 0 ? 0 : weeks);
    }
    return Container(
      key: const ValueKey('programme-event-note'),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(PhosphorIconsRegular.calendarBlank, size: 14, color: gc.accent),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '${t.programmeEventOn(t.longDate(eventDate))} · $countdown',
            style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary, height: 1.35),
          ),
        ),
      ]),
    );
  }

  Widget _adaptationNote(
    GymColors gc,
    ({int week, bool met})? runAdaptation,
    int? liftAdaptationWeek,
  ) {
    final lines = <String>[
      if (runAdaptation != null)
        runAdaptation.met
            ? t.programmeAdaptedRunMet(runAdaptation.week)
            : t.programmeAdaptedRunBack(runAdaptation.week),
      if (liftAdaptationWeek != null) t.programmeAdaptedLift(liftAdaptationWeek),
    ];
    return Container(
      key: const ValueKey('programme-adaptation-note'),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(PhosphorIconsRegular.info, size: 13, color: gc.accent),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  lines[i],
                  style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textSecondary, height: 1.35),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _todayRow(
    GymColors gc,
    DateTime now, {
    required bool startsLater,
    required List<ProgrammeSlot> slots,
    required DateTime? startDate,
  }) {
    final first = slots.isEmpty ? null : _slotInfo(slots.first);
    final String eyebrow;
    final String title;
    final String subtitle;
    IconData icon;
    Color tint;
    if (startsLater && startDate != null) {
      eyebrow = t.programmeStartDateTitle.toUpperCase();
      title = t.programmeStartDate(t.longDate(startDate));
      subtitle = '';
      icon = PhosphorIconsRegular.calendarBlank;
      tint = gc.textSecondary;
    } else if (first == null) {
      eyebrow = '${t.today} · ${t.weekday(now.weekday).toUpperCase()}';
      title = t.restDayShort;
      subtitle = '';
      icon = PhosphorIconsRegular.bed;
      tint = gc.textSecondary;
    } else {
      eyebrow = '${t.today} · ${t.weekday(now.weekday).toUpperCase()}';
      title = first.title;
      subtitle = first.subtitle;
      icon = first.isRun ? PhosphorIconsRegular.personSimpleRun : PhosphorIconsRegular.barbell;
      tint = first.isRun ? gc.accent : gc.info;
    }
    return Pressable(
      key: const ValueKey('programme-today-row'),
      onTap: fit.goHome,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: tint),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(eyebrow,
                    style: AppTheme.f(10, weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.1)),
                const SizedBox(height: 2),
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(13.5, weight: FontWeight.w800, color: gc.text, height: 1.2)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textSecondary)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
        ]),
      ),
    );
  }

  List<Widget> _startView(BuildContext context, GymColors gc) {
    final saved = _inactivePlans();
    return [
      SoftCard(
        key: const ValueKey('programme-start-card'),
        radius: 26,
        borderColor: Colors.transparent,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.programmeNoActivePlan.toUpperCase(),
                style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 1.3)),
            const SizedBox(height: 6),
            Text(t.programmeStartPlan,
                style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text, height: 1.15)),
            const SizedBox(height: 6),
            Text(t.programmeStartPlanBody,
                style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
            const SizedBox(height: 18),
            PrimaryButton(
              key: const ValueKey('programme-choose-plan'),
              label: t.programmeChoosePlan,
              onTap: () => _openBrowse(_BrowseMode.start),
            ),
          ],
        ),
      ),
      if (saved.isNotEmpty) ...[
        const SizedBox(height: 20),
        _sectionTitle(gc, t.programmeSaved),
        const SizedBox(height: 10),
        for (final programme in saved) _savedPlanRow(context, gc, programme),
      ],
    ];
  }

  List<Widget> _completeView(BuildContext context, GymColors gc, Programme programme) {
    final weeks = programme.weeks.length;
    final completedSessions =
        fit.programmeProgress.keys.where((key) => key.startsWith('${programme.id}|')).length;
    final totalKm = programme.weeks.fold<double>(0, (sum, week) => sum + (week.targetKm ?? 0));
    return [
      SoftCard(
        key: const ValueKey('programme-complete-card'),
        radius: 26,
        borderColor: Colors.transparent,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.programmeComplete.toUpperCase(),
                style: AppTheme.f(10.5, weight: FontWeight.w800, color: gc.sage, letterSpacing: 1.3)),
            const SizedBox(height: 6),
            Text(programme.name,
                style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text, height: 1.15)),
            const SizedBox(height: 4),
            Text(t.programmeWeekCount(weeks),
                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _statTile(gc, const ValueKey('programme-stat-weeks'), t.programmeStatWeeks, '$weeks'),
                ),
                if (totalKm > 0) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statTile(gc, const ValueKey('programme-stat-distance'), t.programmeStatDistance,
                        '${totalKm.toStringAsFixed(0)} ${t.runKm}'),
                  ),
                ],
                const SizedBox(width: 10),
                Expanded(
                  child: _statTile(
                      gc, const ValueKey('programme-stat-sessions'), t.programmeStatSessions, '$completedSessions'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(t.programmeCompleteBody,
                style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
          ],
        ),
      ),
      const SizedBox(height: 14),
      PrimaryButton(
        key: const ValueKey('programme-start-next'),
        label: t.programmeStartNext,
        onTap: () => _openBrowse(_BrowseMode.start),
      ),
      const SizedBox(height: 10),
      Center(
        child: Pill(
          key: const ValueKey('programme-complete-done'),
          label: t.done,
          bg: gc.bgRaised2,
          fg: gc.textSecondary,
          fontSize: 12.5,
          hPad: 16,
          vPad: 9,
          onTap: () => fit.setActiveProgramme(null),
        ),
      ),
    ];
  }

  Widget _statTile(GymColors gc, Key key, String label, String value) => Container(
        key: key,
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
        decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(8.5, weight: FontWeight.w800, color: gc.textTertiary, letterSpacing: 0.9)),
            const SizedBox(height: 3),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.f(17, weight: FontWeight.w800, color: gc.text)),
          ],
        ),
      );

  List<Widget> _browseView(BuildContext context, GymColors gc, Programme? active) {
    final inactive = _inactivePlans(excludeId: active?.id);
    final families = ProgrammeCatalogue.rankedFamilies(
      goalType: _goalFilter,
      runGoal: _runGoalFilter,
      preferredDays: 3,
      disciplines: fit.disciplines,
      aim: fit.aim,
    );
    final shown = _showAllFamilies ? families : families.take(3).toList();
    return [
      ScreenHeader(
        title: _browseMode == _BrowseMode.change ? t.programmeSwitchPlan : t.programmeChoosePlan,
        onBack: () => setState(() => _browsing = false),
      ),
      const SizedBox(height: 16),
      if (_browseMode == _BrowseMode.change) ...[
        Text(t.programmeSwitchHint,
            style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35)),
        const SizedBox(height: 12),
      ],
      if (inactive.isNotEmpty) ...[
        _sectionTitle(gc, t.programmeSaved),
        const SizedBox(height: 10),
        for (final programme in inactive) _savedPlanRow(context, gc, programme),
        const SizedBox(height: 8),
      ],
      _goalSelector(gc),
      if (_goalFilter != ProgrammeGoalType.strength) ...[
        const SizedBox(height: 10),
        _distanceSelector(gc),
      ],
      const SizedBox(height: 20),
      _sectionTitle(gc, t.programmeRecommended),
      const SizedBox(height: 10),
      for (final family in shown) _familyCard(context, gc, family),
      if (families.length > 3) ...[
        const SizedBox(height: 4),
        Center(
          child: Pressable(
            key: const ValueKey('programme-show-all'),
            onTap: () => setState(() => _showAllFamilies = !_showAllFamilies),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text(
                _showAllFamilies ? t.programmeShowFewer : t.programmeShowAll(families.length),
                style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.accent),
              ),
            ),
          ),
        ),
      ],
    ];
  }

  String _distanceLabel(RunDistanceGoal goal) => switch (goal) {
        RunDistanceGoal.generalBase => t.runTypeBase,
        RunDistanceGoal.fiveK => t.programmeDistance5k,
        RunDistanceGoal.tenK => t.programmeDistance10k,
        RunDistanceGoal.halfMarathon => t.programmeDistanceHalf,
        RunDistanceGoal.marathon => t.programmeDistanceMarathon,
      };

  Widget _distanceSelector(GymColors gc) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.healthDistance.toUpperCase(),
              style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.1)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final goal in RunDistanceGoal.values)
              Pill(
                key: ValueKey('programme-distance-${goal.name}'),
                label: _distanceLabel(goal),
                bg: _runGoalFilter == goal ? gc.ember : gc.bgRaised,
                fg: _runGoalFilter == goal ? gc.onEmber : gc.textSecondary,
                fontSize: 11.5,
                hPad: 11,
                vPad: 6,
                onTap: () => setState(() {
                  _runGoalFilter = goal;
                  _showAllFamilies = false;
                }),
              ),
          ]),
        ],
      );

  Widget _goalSelector(GymColors gc) {
    Widget option(ProgrammeGoalType value, String label) {
      final selected = _goalFilter == value;
      return Expanded(
        child: Pressable(
          key: ValueKey('programme-goal-${value.name}'),
          onTap: () => setState(() {
            _goalFilter = value;
            _showAllFamilies = false;
          }),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? gc.ember : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              label,
              style: AppTheme.f(12.5, weight: FontWeight.w700, color: selected ? gc.onEmber : gc.textSecondary),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(100)),
      child: Row(children: [
        option(ProgrammeGoalType.strength, t.programmeGoalGym),
        option(ProgrammeGoalType.running, t.programmeGoalRunning),
        option(ProgrammeGoalType.hybrid, t.programmeGoalBoth),
      ]),
    );
  }

  Widget _familyCard(BuildContext context, GymColors gc, ProgrammeFamily family) {
    final days = family.minDaysPerWeek == family.maxDaysPerWeek
        ? t.programmeDaysPerWeek(family.minDaysPerWeek)
        : t.programmeDaysPerWeekRange(family.minDaysPerWeek, family.maxDaysPerWeek);
    final tint = family.isGym ? gc.info : gc.accent;
    return Pressable(
      key: ValueKey('programme-family-${family.id}'),
      onTap: () => _openWizard(family),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(
              family.isGym ? PhosphorIconsRegular.barbell : PhosphorIconsRegular.personSimpleRun,
              size: 19,
              color: tint,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(family.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(15, weight: FontWeight.w800, color: gc.text)),
                const SizedBox(height: 3),
                Text(t.programmeFamilySummary(family.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary)),
                const SizedBox(height: 4),
                Text(days,
                    style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
        ]),
      ),
    );
  }

  Widget _savedPlanRow(BuildContext context, GymColors gc, Programme programme) => Pressable(
        key: ValueKey('programme-saved-${programme.id}'),
        onTap: () {
          fit.setActiveProgramme(programme.id);
          setState(() => _browsing = false);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: gc.emberSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(
                _programmeHasRun(programme)
                    ? PhosphorIconsRegular.personSimpleRun
                    : PhosphorIconsRegular.barbell,
                size: 18,
                color: _programmeHasRun(programme) ? gc.accent : gc.info,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(programme.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text)),
                  const SizedBox(height: 2),
                  Text(
                    programme.isMyWeeklyPlan ? t.programmeRepeating : t.programmeWeekCount(programme.weeks.length),
                    style: AppTheme.f(11, weight: FontWeight.w600, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
          ]),
        ),
      );

  Widget _sectionTitle(GymColors gc, String text) => Text(
        text.toUpperCase(),
        style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4),
      );

  List<Programme> _inactivePlans({String? excludeId}) => [
        for (final programme in fit.programmes)
          if (programme.id != excludeId && !fit.programmeIsFinished(programme)) programme,
      ];

  bool _programmeHasRun(Programme programme) {
    for (final week in programme.weeks) {
      for (final slots in week.days.values) {
        for (final slot in slots) {
          if (slot.isRun) return true;
        }
      }
    }
    return false;
  }

  ({String title, String subtitle, bool isRun, bool missing}) _slotInfo(ProgrammeSlot slot) {
    final template = slot.isRun ? fit.intervalTemplateById(slot.runSessionId!) : null;
    final routine = slot.isStrength ? fit.routineById(slot.routineId!) : null;
    final missing = fit.isProgrammeSlotMissing(slot);
    final rawRef = slot.isRun ? slot.runSessionId : slot.routineId;
    final label = slot.label.trim();
    var title = slot.isRun
        ? (template?.name ?? (label.isNotEmpty ? label : rawRef ?? ''))
        : (routine != null
            ? fit.routineTitle(routine)
            : (label.isNotEmpty ? label : rawRef ?? ''));
    if (title.trim().isEmpty) title = t.programmeMissing;
    final details = <String>[];
    if (missing) {
      details.add([t.programmeMissing, if ((rawRef ?? '').trim().isNotEmpty) rawRef!.trim()].join(' · '));
    } else if (slot.isRun && template != null) {
      if (template.purpose != null) details.add(runSessionPurposeName(template.purpose!));
      final target = templateTargetSummary(template);
      if (target.isNotEmpty) details.add(target);
      if (label.isNotEmpty) details.add(label);
    } else if (slot.isStrength && routine != null) {
      details.add(t.exerciseCount(routine.exerciseIds.length));
      if (label.isNotEmpty) details.add(label);
    } else if (label.isNotEmpty) {
      details.add(label);
    }
    return (title: title, subtitle: details.join(' · '), isRun: slot.isRun, missing: missing);
  }

  Future<void> _openBrowse(_BrowseMode mode) async {
    setState(() {
      _browsing = true;
      _browseMode = mode;
      _showAllFamilies = false;
    });
  }

  Future<void> _openWizard(ProgrammeFamily family) async {
    final result = await showProgrammeWizard(
      context,
      family: family,
      goalType: _goalFilter,
      runGoal: _runGoalFilter,
    );
    if (!mounted || result == null) return;
    setState(() {
      _browsing = false;
      _showAllFamilies = false;
    });
    showNotchToast(
      context,
      t.programmeSavedToast,
      icon: PhosphorIconsFill.checkCircle,
      accent: context.gc.sage,
    );
  }

  Future<void> _showOverflow(BuildContext context, GymColors gc, Programme? active) async {
    final action = await showAppSheet<_ProgrammeMenuAction>(
      context: context,
      builder: (sheetContext) => Container(
        padding: sheetPad(sheetContext),
        decoration: sheetDecoration(gc),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 10),
            if (active != null)
              _menuRow(
                sheetContext,
                gc,
                key: const ValueKey('programme-menu-switch'),
                icon: PhosphorIconsRegular.arrowsLeftRight,
                label: t.programmeSwitchPlan,
                action: _ProgrammeMenuAction.switchPlan,
              ),
            _menuRow(
              sheetContext,
              gc,
              key: const ValueKey('programme-menu-new'),
              icon: PhosphorIconsRegular.plus,
              label: t.programmeNewBlank,
              action: _ProgrammeMenuAction.newBlank,
            ),
            _menuRow(
              sheetContext,
              gc,
              key: const ValueKey('programme-menu-import'),
              icon: PhosphorIconsRegular.downloadSimple,
              label: t.programmeImportPack,
              action: _ProgrammeMenuAction.importPack,
            ),
            if (active != null && !active.isMyWeeklyPlan)
              _menuRow(
                sheetContext,
                gc,
                key: const ValueKey('programme-menu-finish'),
                icon: PhosphorIconsRegular.checkCircle,
                label: t.programmeFinishPlan,
                action: _ProgrammeMenuAction.finishPlan,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case _ProgrammeMenuAction.switchPlan:
        setState(() {
          _browsing = true;
          _browseMode = _BrowseMode.change;
          _showAllFamilies = false;
        });
      case _ProgrammeMenuAction.newBlank:
        final programme = fit.createBlankProgramme();
        fit.openProgrammeEditor(programme.id);
      case _ProgrammeMenuAction.importPack:
        if (context.mounted) showPlanImportSheet(context);
      case _ProgrammeMenuAction.finishPlan:
        final current = fit.activeProgramme;
        if (current == null || current.isMyWeeklyPlan) return;
        final ok = await askConfirm(
          context,
          title: t.programmeFinishTitle,
          body: t.programmeFinishBody,
          confirmLabel: t.programmeFinishPlan,
          danger: true,
        );
        if (ok && mounted) fit.finishProgramme(current.id);
    }
  }

  Widget _menuRow(
    BuildContext sheetContext,
    GymColors gc, {
    required Key key,
    required IconData icon,
    required String label,
    required _ProgrammeMenuAction action,
  }) =>
      Pressable(
        key: key,
        onTap: () => Navigator.of(sheetContext).pop(action),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: gc.border.withValues(alpha: 0.55))),
          ),
          child: Row(children: [
            Icon(icon, size: 18, color: gc.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
            ),
          ]),
        ),
      );
}
