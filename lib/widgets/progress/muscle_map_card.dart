import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../ui_kit.dart';
import '../body_map.dart';

class MuscleMapCard extends StatefulWidget {
  const MuscleMapCard({super.key});

  @override
  State<MuscleMapCard> createState() => _MuscleMapCardState();
}

class _MuscleMapCardState extends State<MuscleMapCard> {
  int _days = 7;
  String? _focus;
  bool _list = false;

  void _setDays(int d) => setState(() {
        _days = d;
        _focus = null;
      });

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    if (_days == 0) return _recoveryCard(gc);
    if (_days < 0) return _untrainedCard(gc);
    final week = _days == 7;
    final sets = week ? fit.muscleSetsThisWeek : fit.muscleSetsOver(_days);
    final heat = week ? fit.muscleHeatThisWeek : fit.muscleHeatOver(_days);
    final focus = _focus;
    final behind = week ? fit.neglectedThisWeek : fit.neglectedMuscles(_days);

    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(gc),
          const SizedBox(height: 16),
          BodyHeatMap(
            intensity: heat,
            focus: focus,
            onTap: (id) => setState(() => _focus = focus == id ? null : id),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text(t.heatLow, style: AppTheme.s(11, color: gc.textTertiary)),
            const SizedBox(width: 8),
            for (int i = 0; i <= heatLevels; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: heatLevelColor(gc, i),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Text(t.heatHigh, style: AppTheme.s(11, color: gc.textTertiary)),
          ]),
          const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(minHeight: 36),
            alignment: Alignment.centerLeft,
            child: focus != null
                ? _readout(gc, focus, sets[focus] ?? 0, heat[focus] ?? 0)
                : Text(
                    sets.isEmpty
                        ? t.muscleMapEmpty
                        : behind.isEmpty
                            ? t.muscleMapHint
                            : t.muscleMapBehind(behind.map(t.muscle).join(' · ')),
                    style: AppTheme.s(13, color: gc.textSecondary),
                  ),
          ),
          if (sets.isNotEmpty) ..._muscleList(gc, sets, heat),
        ],
      ),
    );
  }

  List<Widget> _muscleList(GymColors gc, Map<String, double> sets, Map<String, double> heat) {
    final ids = sets.keys.toList()..sort((a, b) => sets[b]!.compareTo(sets[a]!));
    return [
      const SizedBox(height: 10),
      Divider(height: 1, thickness: 1, color: gc.border),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _list = !_list),
        child: SizedBox(
          height: 44,
          child: Row(children: [
            Expanded(
              child: Text(t.muscleSetsList,
                  style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text)),
            ),
            AnimatedRotation(
              turns: _list ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: Icon(PhosphorIconsBold.caretDown, size: 13, color: gc.textTertiary),
            ),
          ]),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !_list
            ? const SizedBox(width: double.infinity)
            : Column(children: [
                for (final id in ids)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _focus = _focus == id ? null : id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: heatColor(gc, heat[id] ?? 0), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(t.muscle(id),
                              style: AppTheme.f(14,
                                  weight: _focus == id ? FontWeight.w800 : FontWeight.w600, color: gc.text)),
                        ),
                        SizedBox(
                          width: 64,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: LinearProgressIndicator(
                              value: heat[id] ?? 0,
                              minHeight: 5,
                              color: heatColor(gc, heat[id] ?? 0),
                              backgroundColor: gc.bgRaised2,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(fmt((sets[id]! * 2).round() / 2),
                              textAlign: TextAlign.end,
                              style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text)),
                        ),
                      ]),
                    ),
                  ),
              ]),
      ),
    ];
  }

  Widget _header(GymColors gc) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.muscleMap,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SegToggle(
                [
                  SegOption(t.weekTab, _days == 7, () => _setDays(7)),
                  SegOption(t.days30, _days == 30, () => _setDays(30)),
                  SegOption(t.recoveryTab, _days == 0, () => _setDays(0)),
                  SegOption(t.untrainedTab, _days < 0, () => _setDays(-1)),
                ],
                hPad: 10,
                vPad: 5,
                fontSize: 11,
              ),
            ),
          ),
        ],
      );

  Widget _untrainedCard(GymColors gc) {
    final days = fit.daysSinceTrained();
    final focus = _focus;
    final empty = fit.sessions.isEmpty;
    final waiting = fit.untrainedLongest();
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(gc),
          const SizedBox(height: 16),
          BodyUntrainedMap(
            days: days,
            focus: focus,
            onTap: (id) => setState(() => _focus = focus == id ? null : id),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text(t.untrainedRecent, style: AppTheme.s(11, color: gc.textTertiary)),
            const SizedBox(width: 8),
            for (final (i, d) in const [1, 5, 9, 15].indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: untrainedColor(gc, d),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Text(t.untrainedLong, style: AppTheme.s(11, color: gc.textTertiary)),
          ]),
          const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(minHeight: 36),
            alignment: Alignment.centerLeft,
            child: focus != null
                ? Row(children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: untrainedColor(gc, days[focus]), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(t.muscle(focus), style: AppTheme.s(13, weight: FontWeight.w600, color: gc.text)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(days[focus] == null ? t.neverTrained : t.trainedAgo(days[focus]!),
                          style: AppTheme.s(13, color: gc.textSecondary)),
                    ),
                  ])
                : Text(
                    empty
                        ? t.muscleMapEmpty
                        : waiting.isEmpty
                            ? t.untrainedAllRecent
                            : t.untrainedWaiting(waiting.map(t.muscle).join(' · ')),
                    style: AppTheme.s(13, color: gc.textSecondary),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _recoveryCard(GymColors gc) {
    final recovery = fit.muscleRecovery();
    final overall = fit.overallRecovery();
    final tired = fit.stillRecovering();
    final focus = _focus;
    return SoftCard(
      radius: 22,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(gc),
          const SizedBox(height: 14),
          Row(children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: overall / 100,
                    strokeWidth: 4.5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: gc.bgRaised2,
                    color: recoveryColor(gc, overall / 100),
                  ),
                ),
                Text('$overall', style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.recoveryOverall(overall),
                      style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
                  const SizedBox(height: 2),
                  Text(tired.isEmpty ? t.recoveryAllFresh : t.recoveryStill(tired.take(3).map(t.muscle).join(' · ')),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.s(12, color: gc.textSecondary)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 16),
          BodyRecoveryMap(
            recovery: recovery,
            focus: focus,
            onTap: (id) => setState(() => _focus = focus == id ? null : id),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Text(t.recoveryTired, style: AppTheme.s(11, color: gc.textTertiary)),
            const SizedBox(width: 8),
            for (var i = 0; i <= 4; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: recoveryColor(gc, i / 4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Text(t.recoveryFresh, style: AppTheme.s(11, color: gc.textTertiary)),
          ]),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              alignment: Alignment.centerLeft,
              child: focus == null
                  ? Text(t.recoveryHint, style: AppTheme.s(13, color: gc.textSecondary))
                  : _recoveryReadout(gc, focus, recovery[focus] ?? 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recoveryReadout(GymColors gc, String id, double value) {
    final toMid = value < 0.5 ? fit.hoursUntilRecovery(id, 0.5) : null;
    final toReady = value < 0.8 ? fit.hoursUntilRecovery(id, 0.8) : null;
    final (label, color) = value < 0.5
        ? (t.recoveryTired, gc.danger)
        : value < 0.8
            ? (t.recoveryStateMid, gc.warn)
            : (t.recoveryStateReady, gc.sage);
    String when(int h) => h < 48 ? '$h h' : '${(h / 24).round()} ${t.unitDays}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text(t.muscle(id), style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(100)),
          child: Text(label, style: AppTheme.f(11, weight: FontWeight.w700, color: color)),
        ),
        const Spacer(),
        Text('${(value * 100).round()}%', style: AppTheme.d(20, weight: FontWeight.w800, color: gc.text)),
      ]),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        Widget zone(double from, double to, Color c) => Positioned(
              left: w * from + (from > 0 ? 2 : 0),
              width: w * (to - from) - (from > 0 ? 2 : 0),
              top: 3,
              height: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(4)),
              ),
            );
        return SizedBox(
          height: 14,
          child: Stack(clipBehavior: Clip.none, children: [
            zone(0, 0.5, gc.danger),
            zone(0.5, 0.8, gc.warn),
            zone(0.8, 1, gc.sage),
            TweenAnimationBuilder<double>(
              tween: Tween(end: value.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Positioned(
                left: (w * v - 7).clamp(0.0, w - 14),
                top: 0,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: recoveryColor(gc, v),
                    shape: BoxShape.circle,
                    border: Border.all(color: gc.bgRaised, width: 2.5),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
      const SizedBox(height: 10),
      Text(
        [
          if (toMid != null) t.recoveringIn(when(toMid)),
          if (toReady != null) t.readyIn(when(toReady)),
          if (toReady == null) t.recoveryReadyNow,
        ].join(' · '),
        style: AppTheme.s(12.5, color: gc.textSecondary),
      ),
    ]);
  }

  Widget _readout(GymColors gc, String id, double sets, double heat) {
    return Row(children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: heatColor(gc, heat), shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Text(t.muscle(id), style: AppTheme.s(13, weight: FontWeight.w600, color: gc.text)),
      const SizedBox(width: 8),
      Expanded(
        child: Text('${t.setCount(sets.round())} · ${t.ofTarget((heat * 100).round())}',
            style: AppTheme.s(13, color: gc.textSecondary)),
      ),
    ]);
  }
}

