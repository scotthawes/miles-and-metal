import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../services/health_metrics.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../model/run_session.dart';
import '../recorder/android_location.dart';
import '../recorder/ble_hr_transport.dart';
import '../recorder/hr_fallback.dart';
import '../recorder/hr_link.dart';
import '../recorder/hr_source.dart';
import '../recorder/run_recorder.dart';
import '../run_controller.dart';
import '../store/run_store.dart';
import 'run_start_sheet.dart';

String paceText(double? secPerKm) {
  if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0) return '—';
  final seconds = secPerKm.round();
  if (seconds > 3600) return '—';
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

double? paceOf(RunRecorder recorder, {bool partial = false}) {
  final meters = partial ? recorder.partialSplit?.distM.toDouble() ?? 0 : recorder.distanceM;
  final seconds = partial ? recorder.partialSplit?.durSec ?? 0 : recorder.movingSec;
  if (meters < 50 || seconds <= 0) return null;
  return seconds / (meters / 1000);
}

class RunScreen extends StatefulWidget {
  const RunScreen({super.key});

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  late final RunController _run;
  BleHrTransport? _transport;
  HrLink? _link;
  bool _finishing = false;

  RunRecorder get _recorder => _run.recorder;

  @override
  void initState() {
    super.initState();
    HrSource? hr;
    if (Platform.isAndroid && fit.hrStrapId != null) {
      final transport = BleHrTransport();
      final link = HrLink(transport: transport, deviceId: fit.hrStrapId);
      _transport = transport;
      _link = link;
      hr = link;
    }
    _run = RunController(
      recorder: RunRecorder(
        location: AndroidLocation(),
        hrSource: hr,
        type: RunSetup.type,
        sport: RunSetup.sport,
      ),
      store: RunStore.instance,
      fallback: HealthHrFallback(
        read: (from, to) => HealthMetrics.readKey('workoutHr', from, to),
      ),
    )..start();
  }

  @override
  void dispose() {
    _run.dispose();
    _link?.dispose();
    _transport?.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await _run.finish();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.runSaved)));
    fit.popRoute();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return RiseScope(
      id: 'run',
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _run,
          builder: (context, _) {
            final recorder = _recorder;
            final waiting = recorder.state == RecorderState.waitingForFix;
            final bpm = recorder.hr.samples.isEmpty ? null : recorder.hr.samples.last.bpm;
            return SingleChildScrollView(
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: riseAll([
                  Row(children: [
                    RoundAction(
                      label: t.back,
                      onTap: _finish,
                      child: Icon(PhosphorIconsBold.caretLeft, size: 16, color: gc.text),
                    ),
                    const Spacer(),
                    Text(
                      recorder.sport == RunSport.ride ? t.runSportRide : t.runSportRun,
                      style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary, letterSpacing: 1.2),
                    ),
                    const SizedBox(width: 8),
                    Text(runTypeName(recorder.type),
                        style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textTertiary)),
                  ]),
                  const SizedBox(height: 28),
                  if (waiting)
                    Text(t.runWaitingGps,
                        style: AppTheme.f(24, weight: FontWeight.w700, color: gc.textSecondary))
                  else ...[
                    Text(clockLabel(recorder.elapsedSec),
                        style: AppTheme.f(64, weight: FontWeight.w800, color: gc.text, letterSpacing: -2, height: 1)),
                    const SizedBox(height: 18),
                    Row(children: [
                      _stat(gc, t.runDistance, '${(recorder.distanceM / 1000).toStringAsFixed(2)} ${t.runKm}'),
                      const SizedBox(width: 28),
                      _stat(gc, t.runPace, '${paceText(paceOf(recorder))} /${t.runKm}'),
                    ]),
                    if (bpm != null) ...[
                      const SizedBox(height: 14),
                      Row(children: [
                        Icon(PhosphorIconsRegular.heartbeat, size: 18, color: gc.accent),
                        const SizedBox(width: 8),
                        Text('$bpm',
                            style: AppTheme.f(18, weight: FontWeight.w700, color: gc.text)),
                        const SizedBox(width: 8),
                        Text(t.runZone(fit.zoneModel.zoneFor(bpm)),
                            style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary)),
                      ]),
                    ],
                  ],
                  const SizedBox(height: 28),
                  Text(t.runSplits.toUpperCase(),
                      style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                  const SizedBox(height: 8),
                  _splits(gc),
                  const SizedBox(height: 24),
                  if (!waiting) ...[
                    Row(children: [
                      Expanded(
                        child: _action(
                          gc,
                          t.runLap,
                          PhosphorIconsBold.flag,
                          recorder.state == RecorderState.running ? _run.lap : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _action(
                          gc,
                          recorder.state == RecorderState.paused ? t.runResume : t.runPause,
                          recorder.state == RecorderState.paused
                              ? PhosphorIconsBold.play
                              : PhosphorIconsBold.pause,
                          recorder.state == RecorderState.paused ? _run.resume : _run.pause,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPress: _finishing ? null : _finish,
                      child: Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: gc.danger, borderRadius: BorderRadius.circular(26)),
                        child: Text(t.runStopHold,
                            style: AppTheme.f(13, weight: FontWeight.w800, color: gc.onEmber, letterSpacing: 1.2)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(t.runHoldHint,
                          style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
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

  Widget _stat(GymColors gc, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTheme.f(10, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(value, style: AppTheme.f(20, weight: FontWeight.w700, color: gc.text)),
        ],
      );

  Widget _splits(GymColors gc) {
    final splits = _recorder.splits;
    if (splits.isEmpty && (_recorder.partialSplit == null)) {
      return Text('—', style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textTertiary));
    }
    final shown = splits.length <= 5 ? splits : splits.sublist(splits.length - 5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < shown.length; i++)
          _splitRow(gc, '${splits.length - shown.length + i + 1}', shown[i]),
        if (_recorder.partialSplit != null)
          _splitRow(gc, t.runSplitNow, _recorder.partialSplit!, partial: true),
      ],
    );
  }

  Widget _splitRow(GymColors gc, String number, RunSplit split, {bool partial = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
            width: 34,
            child: Text(number, style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textTertiary)),
          ),
          Expanded(
            child: Text('${(split.distM / 1000).toStringAsFixed(2)} ${t.runKm}',
                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary)),
          ),
          Text(clockLabel(split.durSec),
              style: AppTheme.f(14, weight: FontWeight.w700,
                  color: partial ? gc.text : gc.textSecondary)),
        ]),
      );

  Widget _action(GymColors gc, String label, IconData icon, VoidCallback? onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: onTap == null ? gc.textTertiary : gc.text),
            const SizedBox(width: 8),
            Text(label,
                style: AppTheme.f(13, weight: FontWeight.w700,
                    color: onTap == null ? gc.textTertiary : gc.text, letterSpacing: 0.6)),
          ]),
        ),
      );
}
