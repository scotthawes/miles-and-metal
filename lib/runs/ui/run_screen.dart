import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../services/health_metrics.dart';
import '../../services/voice_coach.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../../widgets/ui_kit.dart';
import '../analysis/zones.dart';
import '../intervals/interval_names.dart';
import '../cues/run_cue_lines.dart';
import '../cues/run_cues.dart';
import '../model/run_session.dart';
import '../programmes/programme_model.dart';
import '../recorder/android_location.dart';
import '../recorder/ble_hr_transport.dart';
import '../recorder/hr_fallback.dart';
import '../recorder/hr_link.dart';
import '../recorder/hr_source.dart';
import '../recorder/location_source.dart';
import '../recorder/manual_location.dart';
import '../recorder/run_recorder.dart';
import '../run_controller.dart';
import '../run_service.dart';
import '../store/run_store.dart';
import 'run_start_sheet.dart';
import 'run_summary_sheet.dart';

String paceText(double? secPerKm) {
  if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0) return '—';
  final seconds = secPerKm.round();
  if (seconds > 3600) return '—';
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String speedText(double? mps) {
  if (mps == null || !mps.isFinite || mps <= 0) return '—';
  return (mps * 3.6).toStringAsFixed(1);
}

double? speedOf(RunRecorder recorder) {
  if (recorder.movingSec <= 0 || recorder.distanceM < 50) return null;
  return recorder.distanceM / recorder.movingSec;
}

double? paceOf(RunRecorder recorder, {bool partial = false}) {
  final meters = partial ? recorder.partialSplit?.distM.toDouble() ?? 0 : recorder.distanceM;
  final seconds = partial ? recorder.partialSplit?.durSec ?? 0 : recorder.movingSec;
  if (meters < 50 || seconds <= 0) return null;
  return seconds / (meters / 1000);
}

double? currentPaceOf(RunRecorder recorder) {
  final speed = recorder.currentSpeedMps;
  if (speed == null || speed <= 0) return null;
  return 1000 / speed;
}

class RunScreen extends StatefulWidget {
  const RunScreen({super.key, this.location});

  /// Test hook; production uses the treadmill/manual or platform source.
  final LocationSource? location;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> with WidgetsBindingObserver {
  late final RunController _run;
  late final RunCueRunner _cues = RunCueRunner(
    state: _run.recorder.state,
    splits: _run.recorder.splits.length,
    started: _run.recorder.elapsedSec > 0,
  );
  BleHrTransport? _transport;
  HrLink? _link;
  StreamSubscription<HrLinkState>? _hrStateSub;
  StreamSubscription<String>? _hrFailureSub;
  HrLinkState _hrState = HrLinkState.off;
  String? _hrFailure;
  bool _finishing = false;
  bool _muted = false;
  bool _locationDenied = false;
  LocationSource? _source;
  ProgrammeSlotRef? _programmeSlot;

  RunRecorder get _recorder => _run.recorder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HrSource? hr;
    if (Platform.isAndroid && fit.hrStrapId != null) {
      final transport = BleHrTransport();
      final link = HrLink(transport: transport, deviceId: fit.hrStrapId);
      _transport = transport;
      _link = link;
      _hrState = link.state;
      _hrStateSub = link.states.listen(_onHrState);
      _hrFailureSub = link.failures.listen(_onHrFailure);
      hr = link;
    }
    final treadmill = RunSetup.treadmill;
    final location = widget.location ?? (treadmill ? ManualLocation() : AndroidLocation());
    _source = location;
    final recorder = RunSetup.recorder(location: location, hr: hr);
    RunSetup.checkpoint = null;
    _programmeSlot = RunSetup.programmeSlot;
    RunSetup.programmeSlot = null;
    RunSetup.shoeId = null;
    _run = RunController(
      recorder: recorder,
      store: RunStore.instance,
      zoneModel: fit.zoneModel,
      template: RunSetup.interval,
      onSave: fit.healthSaveRun,
      onSaved: (saved) {
        if (saved.programmeSlot != null) fit.linkSavedRunToProgrammeSlot(saved);
      },
      onForget: fit.healthForgetRun,
      fallback: HealthHrFallback(
        read: (from, to) => HealthMetrics.readKey('workoutHr', from, to),
      ),
    )..start();
    _run.addListener(_speakCues);
    _run.addListener(_updateService);
    RunService.onAction = _onServiceAction;
    unawaited(_watchLocationDenied(location));
    unawaited(RunService.start(
      title: '${runTypeName(recorder.type)} · ${recorder.sport == RunSport.ride ? t.runSportRide : t.runSportRun}',
      detail: _detail(),
      pause: t.runPause,
      resume: t.runResume,
      lap: _lapLabel,
      stop: t.runStopHold,
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_locationDenied) return;
    final source = _source;
    if (source == null) return;
    setState(() => _locationDenied = false);
    unawaited(source.start());
    unawaited(_watchLocationDenied(source));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hrStateSub?.cancel();
    _hrFailureSub?.cancel();
    RunService.onAction = null;
    unawaited(RunService.stop());
    _run.removeListener(_speakCues);
    _run.removeListener(_updateService);
    _run.dispose();
    _link?.dispose();
    _transport?.dispose();
    super.dispose();
  }

  String _detail() =>
      '${(_recorder.distanceM / 1000).toStringAsFixed(2)} ${t.runKm} · ${clockLabel(_recorder.elapsedSec)}';

  String get _lapLabel => _recorder.state == RecorderState.running ? t.runLap : '';

  void _updateService() {
    unawaited(RunService.update(
      detail: _detail(),
      paused: _recorder.state == RecorderState.paused,
      lap: _lapLabel,
    ));
  }

  Future<void> _watchLocationDenied(LocationSource source) async {
    for (var attempt = 0; attempt < 15; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted || _recorder.state != RecorderState.waitingForFix) return;
      if (source.denied) {
        setState(() => _locationDenied = true);
        return;
      }
    }
  }

  void _onServiceAction(String action) {
    switch (action) {
      case 'pause':
        _run.pause();
      case 'resume':
        _run.resume();
      case 'lap':
        _run.lap();
      case 'stop':
        unawaited(_finish());
    }
  }

  void _onHrState(HrLinkState state) {
    final was = _hrState;
    if (mounted) {
      setState(() {
        _hrState = state;
        if (state == HrLinkState.connected) _hrFailure = null;
      });
    }
    if (state == HrLinkState.connected && was == HrLinkState.reconnecting) {
      _speak(t.hrStrapConnected);
    }
  }

  void _onHrFailure(String reason) {
    if (!mounted) return;
    setState(() => _hrFailure = reason);
  }

  String get _hrText {
    if (_hrFailure == 'permission') return t.hrStrapPermission;
    if (_hrFailure == 'scan') return t.hrStrapBluetoothOff;
    if (_hrState == HrLinkState.reconnecting) return t.hrStrapReconnecting;
    if (_hrState == HrLinkState.failed) return t.hrStrapFailed;
    return t.hrStrapSearching;
  }

  void _speak(String text) {
    if (!fit.voiceCoach || _muted) return;
    unawaited(VoiceCoach.say(text, intlLocale));
  }

  void _speakCues() {
    final interval = _run.drainIntervalEvents();
    for (final entered in interval.entered) {
      final zone = entered.step.zone;
      _speak(zone == null
          ? intervalKindName(entered.step.kind)
          : '${intervalKindName(entered.step.kind)} ${t.hrZoneShort(zone)}');
    }
    for (final remaining in interval.countdowns) {
      _speak('$remaining');
    }
    final recorder = _recorder;
    final events = _cues.update(
      state: recorder.state,
      splits: recorder.splits,
      ms: DateTime.now().millisecondsSinceEpoch,
      bpm: recorder.hr.samples.isEmpty ? null : recorder.hr.samples.last.bpm,
      band: bandFor(recorder.type, fit.zoneModel, overrides: fit.zoneBands),
    );
    for (final event in events) {
      _speak(_cueLine(event));
    }
  }

  String _cueLine(RunCueEvent event) {
    final split = event.split;
    return switch (event.cue) {
      RunCue.start => t.runCueStart,
      RunCue.pause => t.runCuePause,
      RunCue.resume => t.runCueResume,
      RunCue.stop => t.runCueStop,
      RunCue.split => splitCueLine(
          split: split!,
          number: _splitNumber(split),
          samples: _recorder.hr.between(split.startMs, split.startMs + split.durSec * 1000),
          model: fit.zoneModel,
          plain: (number, time) => t.runCueSplit(number, time),
          detailed: (time, pace, hr, zone) => t.runCueSplitDetail(time, pace, hr, zone),
          clock: clockLabel,
        ),
      RunCue.tooFast => t.runCueTooFast,
      RunCue.tooSlow => t.runCueTooSlow,
    };
  }

  int _splitNumber(RunSplit split) {
    final index = _recorder.splits.indexOf(split);
    return index < 0 ? _recorder.splits.length : index + 1;
  }

  Widget _locationBanner(GymColors gc) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(PhosphorIconsRegular.mapPin, size: 18, color: gc.warn),
            const SizedBox(width: 10),
            Expanded(
              child: Text(t.runLocationOff,
                  style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text, height: 1.35)),
            ),
          ]),
          const SizedBox(height: 10),
          Pill(
            label: t.settings,
            bg: gc.emberSoft,
            fg: gc.text,
            fontSize: 12,
            onTap: () => AppSettings.openAppSettings(type: AppSettingsType.settings),
          ),
        ]),
      );

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    var run = await _run.stop();
    if (_programmeSlot != null) run = run.withProgrammeSlot(_programmeSlot);
    RunService.onAction = null;
    await RunService.stop();
    if (!mounted) return;
    final choice = await showRunSummarySheet(context, run);
    if (!mounted) return;
    if (choice?.discard ?? false) {
      await _run.discard();
    } else {
      final name = choice?.name ?? run.name;
      await _run.save(name == run.name ? run : run.withName(name));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.runSaved)));
      }
    }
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
                    const SizedBox(width: 8),
                    RoundAction(
                      label: _muted ? t.runCueUnmute : t.runCueMute,
                      onTap: () => setState(() => _muted = !_muted),
                      child: Icon(
                        _muted ? PhosphorIconsBold.speakerSlash : PhosphorIconsBold.speakerHigh,
                        size: 16,
                        color: gc.text,
                      ),
                    ),
                  ]),
                  const SizedBox(height: 28),
                  if (waiting && _locationDenied)
                    _locationBanner(gc)
                  else if (waiting)
                    Text(t.runWaitingGps,
                        style: AppTheme.f(24, weight: FontWeight.w700, color: gc.textSecondary))
                  else ...[
                    Text(clockLabel(recorder.elapsedSec),
                        style: AppTheme.f(64, weight: FontWeight.w800, color: gc.text, letterSpacing: -2, height: 1)),
                    const SizedBox(height: 18),
                    Row(children: [
                      _stat(gc, t.runDistance, '${(recorder.distanceM / 1000).toStringAsFixed(2)} ${t.runKm}'),
                      const SizedBox(width: 28),
                      _stat(
                        gc,
                        recorder.sport == RunSport.ride ? t.runSpeed : t.runNow,
                        recorder.sport == RunSport.ride
                            ? '${speedText(recorder.currentSpeedMps)} ${t.runKph}'
                            : '${paceText(currentPaceOf(recorder))} /${t.runKm}',
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      _stat(gc, t.runMoving, clockLabel(recorder.movingSec)),
                      const SizedBox(width: 28),
                      _stat(
                        gc,
                        t.runAvgPace,
                        recorder.sport == RunSport.ride
                            ? '${speedText(speedOf(recorder))} ${t.runKph}'
                            : '${paceText(paceOf(recorder))} /${t.runKm}',
                      ),
                    ]),
                    if (bpm != null || _hrState != HrLinkState.connected) ...[
                      const SizedBox(height: 14),
                      Row(children: [
                        Icon(PhosphorIconsRegular.heartbeat, size: 18, color: gc.accent),
                        const SizedBox(width: 8),
                        if (bpm != null) ...[
                          Text('$bpm',
                              style: AppTheme.f(18, weight: FontWeight.w700, color: gc.text)),
                          const SizedBox(width: 8),
                          Text(t.runZone(fit.zoneModel.zoneFor(bpm)),
                              style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary)),
                        ] else
                          Expanded(
                            child: Text(
                              _hrText,
                              style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textTertiary),
                            ),
                          ),
                      ]),
                    ],
                    if (_run.intervalProgress case final step?) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(18)),
                        child: Row(children: [
                          Container(
                            width: 4,
                            height: 42,
                            decoration: BoxDecoration(color: gc.accent, borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                [
                                  intervalKindName(step.step.kind),
                                  if (step.step.zone != null) t.hrZoneShort(step.step.zone!),
                                  if (stepTargetName(step.step.target).isNotEmpty)
                                    stepTargetName(step.step.target),
                                ].join(' · ').toUpperCase(),
                                style: AppTheme.f(10.5,
                                      weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                              const SizedBox(height: 2),
                              Text(
                                step.remainingSec != null
                                    ? clockLabel(step.remainingSec!)
                                    : '${step.remainingM!.round()} ${t.runM}',
                                style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text),
                              ),
                            ]),
                          ),
                          if (!step.last && step.next != null)
                            Flexible(
                              child: Text(
                                intervalKindName(step.next!.kind),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textTertiary),
                              ),
                            ),
                        ]),
                      ),
                      if (_run.template case final template?
                          when template.purpose != null || template.notes.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (template.purpose != null)
                              Text(runSessionPurposeName(template.purpose!).toUpperCase(),
                                  style: AppTheme.f(10, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.2)),
                            if (template.purpose != null && template.notes.trim().isNotEmpty)
                              const SizedBox(width: 10),
                            if (template.notes.trim().isNotEmpty)
                              Expanded(
                                child: Text(template.notes.trim(),
                                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.35)),
                              ),
                          ]),
                        ),
                    ],
                  ],
                  const SizedBox(height: 28),
                  Text(t.runSplits.toUpperCase(),
                      style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                  const SizedBox(height: 8),
                  _splits(gc),
                  if (recorder.laps.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(t.runLap.toUpperCase(),
                        style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
                    const SizedBox(height: 8),
                    for (var i = 0; i < recorder.laps.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(children: [
                          SizedBox(
                            width: 34,
                            child: Text('${i + 1}',
                                style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textTertiary)),
                          ),
                          Expanded(
                            child: Text('${(recorder.laps[i].distM / 1000).toStringAsFixed(2)} ${t.runKm}',
                                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary)),
                          ),
                          Icon(PhosphorIconsRegular.flag, size: 14, color: gc.textTertiary),
                        ]),
                      ),
                  ],
                  if (recorder.source == RunSource.manual) ...[
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                        child: _action(gc, '+0.1 ${t.runKm}', PhosphorIconsBold.plus,
                            () => _run.addManualDistance(100)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _action(gc, '+1.0 ${t.runKm}', PhosphorIconsBold.plus,
                            () => _run.addManualDistance(1000)),
                      ),
                    ]),
                  ],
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
