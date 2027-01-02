import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../log/training_log.dart';
import '../../screens/sticker_screen.dart' show showRunStickerEditor;
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/glass.dart';
import '../../widgets/liquid_notch.dart';
import '../../widgets/sheet_page.dart';
import '../../widgets/svg_icon.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../analysis/best_efforts.dart';
import '../analysis/elevation.dart';
import '../analysis/route_simplify.dart';
import '../analysis/zones.dart';
import '../export/run_export.dart';
import '../intervals/interval_names.dart';
import '../intervals/interval_runner.dart';
import '../model/run_session.dart';
import '../store/run_store.dart';
import 'run_hr_chart.dart';
import 'run_screen.dart' show paceText;
import 'run_start_sheet.dart' show runTypeName;

String bestEffortDistanceLabel(BestEffortDistance distance) => switch (distance) {
      BestEffortDistance.oneKilometre => t.bestEffort1k,
      BestEffortDistance.oneMile => t.bestEffortMile,
      BestEffortDistance.fiveKilometres => t.programmeDistance5k,
      BestEffortDistance.tenKilometres => t.programmeDistance10k,
      BestEffortDistance.halfMarathon => t.programmeDistanceHalf,
      BestEffortDistance.marathon => t.programmeDistanceMarathon,
    };

class RunDetailScreen extends StatefulWidget {
  const RunDetailScreen({super.key, this.seed});

  final RunSession? seed;

  @override
  State<RunDetailScreen> createState() => _RunDetailScreenState();
}

class _RunDetailScreenState extends State<RunDetailScreen> {
  late Future<RunSession?> _run = widget.seed == null ? _load() : Future.value(widget.seed);

  Future<RunSession?> _load() async {
    final id = fit.activeRunId;
    if (id == null) return null;
    try {
      return await RunStore.instance.load(id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _edit(RunSession run) async {
    final edited = await showRunEditSheet(context, run);
    if (edited == null || !mounted) return;
    final saved = await fit.healthSaveRun(edited, update: true);
    await TrainingLog.instance.saveRun(saved);
    if (mounted) setState(() => _run = Future.value(saved));
  }

  Future<void> _share(RunSession run) async {
    try {
      await shareRunGpx(run);
    } catch (_) {
      if (mounted) {
        showNotchToast(context, t.runExportFailed,
            icon: PhosphorIconsFill.warningCircle, accent: context.gc.warn);
      }
    }
  }

  Future<void> _delete(RunSession run) async {
    final messenger = ScaffoldMessenger.of(context);
    await TrainingLog.instance.deleteRun(run.id);
    unawaited(fit.healthForgetRun(run));
    if (!mounted) return;
    fit.popRoute();
    messenger.showSnackBar(SnackBar(
      content: Text(t.runDeleted),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: t.undo,
        onPressed: () async {
          final saved = await fit.healthSaveRun(run, update: true);
          await TrainingLog.instance.saveRun(saved);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return FutureBuilder<RunSession?>(
      future: _run,
      builder: (context, snapshot) {
        final run = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (run == null) {
          return SheetPage(
            title: t.runsTitle,
            onBack: fit.popRoute,
            children: [
              Text(t.runMissing,
                  style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary)),
            ],
          );
        }
        final zones = zoneTimeOf(run, fit.zoneModel);
        final hasRoute = run.route.length > 1;
        final efforts = bestEffortsInRun(run);
        final bests = personalBests(TrainingLog.instance.runs);
        bool isPersonalBest(BestEffort effort) {
          final stored = bests[effort.distance];
          return stored == null ||
              stored.runId == effort.runId ||
              compareBestEfforts(effort, stored) < 0;
        }
        return RiseScope(
          id: 'run-detail',
          child: SheetPage(
            title: run.name.isEmpty ? runTypeName(run.type) : run.name,
            eyebrow: '${runTypeName(run.type)} · ${t.longDate(run.start.toLocal())}',
            onBack: fit.popRoute,
            actions: [
              if (hasRoute)
                IconButton(
                  onPressed: () => _share(run),
                  icon: Icon(PhosphorIconsRegular.shareNetwork, size: 18, color: gc.textSecondary),
                ),
              IconButton(
                onPressed: () => showRunStickerEditor(context, run),
                icon: Icon(PhosphorIconsRegular.imageSquare, size: 18, color: gc.textSecondary),
              ),
              IconButton(
                onPressed: () async {
                  try {
                    await shareRunFit(run);
                  } catch (_) {
                    if (context.mounted) {
                      showNotchToast(context, t.runExportFailed,
                          icon: PhosphorIconsFill.warningCircle, accent: context.gc.warn);
                    }
                  }
                },
                icon: Icon(PhosphorIconsRegular.export, size: 18, color: gc.textSecondary),
              ),
              IconButton(
                onPressed: () => _edit(run),
                icon: Icon(PhosphorIconsRegular.pencilSimple, size: 18, color: gc.textSecondary),
              ),
              IconButton(
                onPressed: () => _delete(run),
                icon: Icon(PhosphorIconsRegular.trash, size: 18, color: gc.textSecondary),
              ),
            ],
            children: [
              Rise(index: 0, child: _stats(gc, run)),
              if (hasRoute) ...[
                const SizedBox(height: 16),
                Rise(index: 1, child: _route(gc, run)),
              ],
              const SizedBox(height: 22),
              Rise(index: 2, child: _splits(gc, run)),
              if (efforts.isNotEmpty) ...[
                const SizedBox(height: 22),
                Rise(index: 7, child: _bestEfforts(gc, efforts, isPersonalBest)),
              ],
              if (run.laps.isNotEmpty) ...[
                const SizedBox(height: 18),
                Rise(index: 3, child: _laps(gc, run)),
              ],
              if (run.interval case final snapshot?) ...[
                const SizedBox(height: 22),
                Rise(index: 6, child: _intervals(gc, snapshot)),
              ],
              if (run.hr.length > 1) ...[
                const SizedBox(height: 22),
                Rise(
                  index: 4,
                  child: RunHrChart(samples: run.hr, model: fit.zoneModel),
                ),
              ],
              if (run.hr.length > 1 && zones.any((value) => value > 0)) ...[
                const SizedBox(height: 16),
                Rise(index: 5, child: RunZoneBars(seconds: zones)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _stats(GymColors gc, RunSession run) {
    final km = run.distanceM / 1000;
    final pace = run.movingSec <= 0 || km <= 0 ? null : (run.movingSec / km).round();
    final speed = run.movingSec <= 0 ? null : (km / run.movingSec * 3600);
    final gain = elevationGainM(run.route);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: _stat(gc, t.runDistance, '${km.toStringAsFixed(2)} ${t.runKm}')),
            Expanded(child: _stat(gc, t.runMoving, clockLabel(run.movingSec))),
            Expanded(
              child: run.sport == RunSport.ride
                  ? _stat(gc, t.runSpeed, speed == null ? '—' : '${speed.toStringAsFixed(1)} ${t.runKph}')
                  : _stat(gc, t.runPace, pace == null ? '—' : paceText(pace.toDouble())),
            ),
          ]),
          if (run.avgHr != null || run.maxHr != null) ...[
            const SizedBox(height: 14),
            _line(
              gc,
              PhosphorIconsRegular.heartbeat,
              [
                t.hrTitle,
                if (run.avgHr != null) '${run.avgHr} ${t.hrBpm}',
                if (run.maxHr != null) t.hrMaxShort(run.maxHr!),
              ].join(' · '),
            ),
          ],
          if (gain != null) ...[
            const SizedBox(height: 8),
            _line(gc, PhosphorIconsRegular.mountains, '${t.healthElevation} · $gain ${t.runM}'),
          ],
          if (run.migratedFrom case final from?) ...[
            const SizedBox(height: 8),
            _line(
              gc,
              PhosphorIconsRegular.clockCounterClockwise,
              '${t.runMigratedFrom} · ${t.longDate(DateTime.tryParse(from)?.toLocal() ?? run.start.toLocal())}',
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(GymColors gc, IconData icon, String text) => Row(children: [
        Icon(icon, size: 15, color: gc.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary)),
        ),
      ]);

  Widget _route(GymColors gc, RunSession run) => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 190,
          color: gc.bgRaised,
          child: CustomPaint(
            painter: _RoutePainter(simplifyRoute(run.route), gc.accent, gc.textTertiary),
            child: const SizedBox.expand(),
          ),
        ),
      );

  Widget _intervals(GymColors gc, Map<String, dynamic> snapshot) {
    final steps = [
      for (final row in (snapshot['steps'] as List? ?? const []).whereType<Map>())
        IntervalRecord.fromJson(row.cast<String, dynamic>()),
    ];
    if (steps.isEmpty) return const SizedBox.shrink();
    String planned(IntervalRecord record) => record.step.seconds != null
        ? clockLabel(record.step.seconds!)
        : '${record.step.meters} ${t.runM}';
    String actual(IntervalRecord record) => !record.reached
        ? '—'
        : record.step.seconds != null
            ? clockLabel(record.actualSec)
            : '${record.actualM.round()} ${t.runM}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.intervalTitle.toUpperCase(),
            style: AppTheme.f(10.5,
                weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 8),
        Row(children: [
          const SizedBox(width: 110),
          Expanded(
            child: Text(t.intervalPlanned.toUpperCase(),
                style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1)),
          ),
          Text(t.intervalActual.toUpperCase(),
              style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1)),
        ]),
        for (final record in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                width: 110,
                child: Text(intervalKindName(record.step.kind),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary)),
              ),
              Expanded(
                child: Text(planned(record),
                    style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textTertiary)),
              ),
              Text(actual(record), style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
            ]),
          ),
      ],
    );
  }

  Widget _splits(GymColors gc, RunSession run) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.runSplits.toUpperCase(),
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          for (var i = 0; i < run.splits.length; i++)
            _splitRow(
              gc,
              '${i + 1}',
              run.splits[i],
              averageHrIn(run.hr, run.splits[i].startMs, run.splits[i].durSec),
            ),
        ],
      );

  Widget _splitRow(GymColors gc, String number, RunSplit split, int? avgHr) {
    final km = split.distM / 1000;
    final pace = split.durSec <= 0 || km <= 0 ? null : (split.durSec / km).round();
    final distance = '${km.toStringAsFixed(2)} ${t.runKm}${avgHr == null ? '' : ' · $avgHr ${t.hrBpm}'}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: Text(number, style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textTertiary)),
        ),
        Expanded(
          child: Text(distance,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary)),
        ),
        SizedBox(
          width: 76,
          child: Text(pace == null ? '—' : paceText(pace.toDouble()),
              textAlign: TextAlign.end,
              style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textTertiary)),
        ),
        SizedBox(
          width: 62,
          child: Text(clockLabel(split.durSec),
              textAlign: TextAlign.end,
              style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
        ),
      ]),
    );
  }

  Widget _bestEfforts(GymColors gc, List<BestEffort> efforts, bool Function(BestEffort) isPersonalBest) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.runBestEfforts.toUpperCase(),
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          for (final effort in efforts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Text(bestEffortDistanceLabel(effort.distance),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary)),
                ),
                if (isPersonalBest(effort)) ...[
                  Text(t.runPb,
                      style: AppTheme.f(11, weight: FontWeight.w800, color: gc.accent)),
                  const SizedBox(width: 10),
                ],
                Text(clockLabel(effort.durationSec.round()),
                    textAlign: TextAlign.end,
                    style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
              ]),
            ),
        ],
      );

  Widget _laps(GymColors gc, RunSession run) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.runLap,
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          for (var i = 0; i < run.laps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(
                  width: 34,
                  child: Text('${i + 1}',
                      style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textTertiary)),
                ),
                Expanded(
                  child: Text('${(run.laps[i].distM / 1000).toStringAsFixed(2)} ${t.runKm}',
                      style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary)),
                ),
                Icon(
                  run.laps[i].manual ? PhosphorIconsRegular.handPointing : PhosphorIconsRegular.flag,
                  size: 14,
                  color: run.laps[i].manual ? gc.accent : gc.textTertiary,
                ),
              ]),
            ),
        ],
      );

  Widget _stat(GymColors gc, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: AppTheme.f(10, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(value, style: AppTheme.f(18, weight: FontWeight.w700, color: gc.text)),
        ],
      );
}

Future<RunSession?> showRunEditSheet(BuildContext context, RunSession run) =>
    showAppSheet<RunSession>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _RunEditSheet(run: run),
    );

class _RunEditSheet extends StatefulWidget {
  const _RunEditSheet({required this.run});

  final RunSession run;

  @override
  State<_RunEditSheet> createState() => _RunEditSheetState();
}

class _RunEditSheetState extends State<_RunEditSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.run.name);
  late RunType _type = widget.run.type;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: sheetPad(context),
      decoration: sheetDecoration(gc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text(t.runEditTitle,
              style: AppTheme.f(21, weight: FontWeight.w700, color: gc.text)),
          const SizedBox(height: 16),
          Text(t.nameLabel,
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
            child: TextField(
              controller: _name,
              style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text),
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          const SizedBox(height: 16),
          Text(t.runTypeTitle.toUpperCase(),
              style: AppTheme.f(10.5,
                  weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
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
                      style: AppTheme.f(13,
                          weight: FontWeight.w600,
                          color: _type == type ? gc.onEmber : gc.textSecondary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: t.save,
            icon: Ic.checkBold,
            onTap: () => Navigator.of(context).pop(
              widget.run.withName(_name.text.trim()).withType(_type),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.points, this.routeColor, this.startColor);

  final List<GeoPoint> points;
  final Color routeColor;
  final Color startColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    var minLat = points.first.lat, maxLat = points.first.lat;
    var minLon = points.first.lon, maxLon = points.first.lon;
    for (final p in points) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLon = math.min(minLon, p.lon);
      maxLon = math.max(maxLon, p.lon);
    }
    final midLat = (minLat + maxLat) / 2;
    final lonScale = math.cos(midLat * math.pi / 180).abs();
    final spanLat = math.max(maxLat - minLat, 1e-9);
    final spanLon = math.max((maxLon - minLon) * lonScale, 1e-9);
    const pad = 18.0;
    final scale = math.min((size.width - pad * 2) / spanLon, (size.height - pad * 2) / spanLat);
    final dx = (size.width - spanLon * scale) / 2;
    final dy = (size.height - spanLat * scale) / 2;

    Offset at(GeoPoint p) => Offset(
          dx + (p.lon - minLon) * lonScale * scale,
          size.height - dy - (p.lat - minLat) * scale,
        );

    final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) {
      final o = at(p);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(points.first), 5, Paint()..color = startColor);
    canvas.drawCircle(at(points.last), 5, Paint()..color = routeColor);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.points != points || old.routeColor != routeColor || old.startColor != startColor;
}
