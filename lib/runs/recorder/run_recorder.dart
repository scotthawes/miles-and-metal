import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import '../analysis/splits.dart';
import '../model/run_session.dart';
import 'adaptive_interval.dart';
import 'auto_pause.dart';
import 'distance.dart';
import 'hr_source.dart';
import 'hr_tracker.dart';
import 'location_source.dart';

enum RecorderState { idle, waitingForFix, running, paused, stopped }

class RunRecorder {
  RunRecorder({
    required this.location,
    this.hrSource,
    this.autoPause = false,
    this.splitM = 1000,
    this.name = '',
    this.type = RunType.free,
    this.sport = RunSport.run,
    this.source = RunSource.gps,
    this.shoeId,
  });

  final LocationSource location;
  final HrSource? hrSource;
  final bool autoPause;
  final double splitM;
  final String name;
  final RunType type;
  final RunSport sport;
  final RunSource source;
  final String? shoeId;

  RunRecorder.restore({
    required this.location,
    this.hrSource,
    this.autoPause = false,
    this.splitM = 1000,
    this.name = '',
    this.type = RunType.free,
    this.sport = RunSport.run,
    this.source = RunSource.gps,
    this.shoeId,
    required Map<String, dynamic> checkpoint,
  }) {
    final start = (checkpoint['start'] as num?)?.toInt();
    if (start == null) return;
    _startMs = start;
    _lastMs = (checkpoint['last'] as num?)?.toInt() ?? start;
    _pausedMs = (checkpoint['pausedMs'] as num?)?.toInt() ?? 0;
    _lapStartM = (checkpoint['lapStart'] as num?)?.toDouble() ?? 0;
    _distance.seed((checkpoint['distance'] as num?)?.toDouble() ?? 0);
    _splits = SplitBuilder(
      startMs: start,
      splitM: splitM,
      lastMs: (checkpoint['lastSplitMs'] as num?)?.toInt() ?? start,
      splitStartM: (checkpoint['splitStart'] as num?)?.toDouble() ?? 0,
      gapMs: (checkpoint['splitGapMs'] as num?)?.toInt() ?? 0,
    )..splits.addAll([
        for (final split in (checkpoint['splits'] as List? ?? const []))
          RunSplit.fromJson((split as Map).cast<String, dynamic>()),
      ]);
    _laps.addAll([
      for (final lap in (checkpoint['laps'] as List? ?? const []))
        RunLap.fromJson((lap as Map).cast<String, dynamic>()),
    ]);
    _route.addAll([
      for (final point in (checkpoint['route'] as List? ?? const []))
        GeoPoint.fromJson((point as List<dynamic>)),
    ]);
    _hr.addAll([
      for (final sample in (checkpoint['hr'] as List? ?? const []))
        HrSample.fromJson((sample as List).cast<dynamic>()),
    ]);
    _gapMs = (checkpoint['gapMs'] as num?)?.toInt() ?? 0;
    _restoreGapFromMs = (checkpoint['restoreGapFrom'] as num?)?.toInt() ?? _lastMs;
    _pauseStartMs = (checkpoint['pauseStart'] as num?)?.toInt();
    _restoredPaused = checkpoint['paused'] == true;
    // Checkpoints written before this was saved have no key; they used to
    // come back as manual pauses, so absence keeps that behaviour.
    _restoredManualPaused = checkpoint['manualPaused'] != false;
    _restored = true;
  }

  final DistanceAccumulator _distance = DistanceAccumulator();
  final AutoPause _autoPause = AutoPause();
  final HrTracker _hr = HrTracker();
  final List<RunLap> _laps = [];
  final List<GeoPoint> _route = [];

  StreamSubscription<GeoFix>? _subscription;
  StreamSubscription<HrSample>? _hrSub;
  SplitBuilder? _splits;
  RecorderState _state = RecorderState.idle;
  int? _startMs;
  int? _lastMs;
  int? _pauseStartMs;
  double? _fixSpeedMps;
  Duration? _sample;
  int _stillFixes = 0;
  bool _still = false;
  int _pausedMs = 0;
  int _gapMs = 0;
  int? _restoreGapFromMs;
  double _lapStartM = 0;
  bool _manualPaused = false;
  bool _restored = false;
  bool _restoredPaused = false;
  bool _restoredManualPaused = true;

  RecorderState get state => _state;
  double get distanceM => _distance.meters;
  List<RunSplit> get splits => _splits?.splits ?? const [];
  List<RunLap> get laps => List.unmodifiable(_laps);
  HrTracker get hr => _hr;

  Map<String, dynamic> snapshot() => {
        'v': 1,
        'sport': sport.name,
        'type': type.name,
        'source': source.name,
        if (shoeId != null && shoeId!.isNotEmpty) 'shoeId': shoeId,
        'start': _startMs,
        'last': _lastMs,
        'pausedMs': _pausedMs,
        'pauseStart': _pauseStartMs,
        'gapMs': _gapMs,
        'restoreGapFrom': _restoreGapFromMs,
        'distance': _distance.meters,
        'lapStart': _lapStartM,
        'laps': [for (final lap in _laps) lap.toJson()],
        'splits': [for (final split in splits) split.toJson()],
        'route': [for (final point in _route) point.toJson()],
        'hr': [for (final sample in _hr.samples) sample.toJson()],
        'lastSplitMs': _splits?.lastMs,
        'splitStart': _splits?.splitStartM,
        'splitGapMs': _splits?.pendingGapMs ?? 0,
        'paused': _state == RecorderState.paused,
        'manualPaused': _manualPaused,
      };

  int get elapsedSec {
    if (_startMs == null || _lastMs == null) return 0;
    final elapsed = _lastMs! - _startMs! - _gapMs;
    return elapsed < 0 ? 0 : (elapsed / 1000).round();
  }

  int get movingSec {
    if (_startMs == null || _lastMs == null) return 0;
    final open = _pauseStartMs == null ? 0 : _lastMs! - _pauseStartMs!;
    final moving = _lastMs! - _startMs! - _pausedMs - open - _gapMs;
    return moving < 0 ? 0 : (moving / 1000).round();
  }

  double? get currentSpeedMps {
    if (_state == RecorderState.paused || _state == RecorderState.stopped) return 0;
    final reported = _fixSpeedMps;
    if (reported != null) return reported;
    if (_route.length < 2) return null;
    final a = _route[_route.length - 2];
    final b = _route.last;
    final dt = b.ms - a.ms;
    if (dt <= 0) return null;
    return haversineMeters(a.lat, a.lon, b.lat, b.lon) / (dt / 1000);
  }

  RunSplit? get partialSplit =>
      _splits?.partial(totalM: distanceM, ms: _lastMs ?? 0);

  void start() {
    if (_state != RecorderState.idle) return;
    final wasRestored = _restored;
    _state = wasRestored ? RecorderState.running : RecorderState.waitingForFix;
    if (wasRestored) {
      _restored = false;
      _distance.reset();
      if (_restoredPaused) {
        _restoredPaused = false;
        _manualPaused = _restoredManualPaused;
        if (!_manualPaused) _autoPause.paused = true;
        _state = RecorderState.paused;
        _pauseStartMs ??= _lastMs;
      }
    }
    _subscription = location.fixes.listen(_onFix);
    _fixSpeedMps = null;
    _stillFixes = 0;
    _still = false;
    _sample = null;
    _syncSample();
    location.start();
    final hr = hrSource;
    if (hr != null) {
      if (!wasRestored) _hr.clear();
      _hrSub = hr.samples.listen(_hr.add);
      unawaited(hr.connect());
    }
  }

  void pause() {
    if (_state != RecorderState.running) return;
    _manualPaused = true;
    _state = RecorderState.paused;
    _pauseStartMs ??= _lastMs;
    _syncSample();
  }

  void resume() {
    if (_state != RecorderState.paused || !_manualPaused) return;
    _manualPaused = false;
    _state = RecorderState.running;
    _syncSample();
  }

  void lap() {
    if (_state != RecorderState.running) return;
    _laps.add(RunLap(
      startMs: _lastMs ?? 0,
      distM: (distanceM - _lapStartM).round(),
      manual: true,
    ));
    _lapStartM = distanceM;
  }

  Future<RunSession> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    await location.stop();
    await _hrSub?.cancel();
    _hrSub = null;
    final hr = hrSource;
    if (hr != null) {
      await hr.disconnect().timeout(const Duration(seconds: 5), onTimeout: () {});
    }
    _state = RecorderState.stopped;

    final start = _startMs ?? 0;
    final end = _lastMs ?? start;
    final hrSamples = _hr.between(start, end);
    final summary = HrTracker.summarise(hrSamples);
    return RunSession(
      id: 'run-$start',
      start: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
      end: DateTime.fromMillisecondsSinceEpoch(end, isUtc: true),
      sport: sport,
      type: type,
      name: name,
      elapsedSec: elapsedSec,
      movingSec: movingSec,
      distanceM: distanceM,
      source: source,
      avgHr: summary.avg,
      maxHr: summary.max,
      hr: hrSamples,
      splits: List.of(splits),
      laps: List.of(_laps),
      route: List.of(_route),
      shoeId: shoeId,
    );
  }

  void _syncSample() {
    final wanted = _sampleFor();
    if (wanted == _sample) return;
    _sample = wanted;
    location.setInterval(wanted);
  }

  Duration _sampleFor() {
    if (_state == RecorderState.paused) return kStillSample;
    if (autoPause && _state == RecorderState.running && !_autoPause.paused) return kMovingSample;
    return _still ? kStillSample : kMovingSample;
  }

  void _readStillness(double? speedMps) {
    if (speedMps == null || speedMps > kMovingSpeedMps) {
      _stillFixes = 0;
      _still = false;
    } else if (++_stillFixes >= 2) {
      _still = true;
    }
  }

  void _onFix(GeoFix fix) {
    if (_state == RecorderState.waitingForFix) {
      _startMs = fix.ms;
      _lastMs = fix.ms;
      _splits = SplitBuilder(startMs: fix.ms, splitM: splitM);
      _distance.reset();
      _distance.add(fix);
      _addRoutePoint(fix);
      _state = RecorderState.running;
      return;
    }

    if (_state != RecorderState.running && _state != RecorderState.paused) return;

    if (kDebugMode && _lastMs != null && fix.ms - _lastMs! > 10000) {
      debugPrint('[run] gps gap ${fix.ms - _lastMs!}ms');
    }
    _lastMs = fix.ms;
    _fixSpeedMps = fix.speedMps;
    _readStillness(fix.speedMps);
    _syncSample();

    if (_state == RecorderState.paused) {
      if (autoPause && !_manualPaused && _autoPause.update(fix.speedMps, fix.ms)) {
        _resumeAt(fix.ms);
        _addRoutePoint(fix);
      }
      return;
    }

    _addRoutePoint(fix);

    var restoreGapMs = 0;
    final restoreFrom = _restoreGapFromMs;
    if (restoreFrom != null) {
      _restoreGapFromMs = null;
      restoreGapMs = fix.ms - restoreFrom;
      if (restoreGapMs > 0) {
        _gapMs += restoreGapMs;
        _splits?.addGap(restoreGapMs);
      }
    }

    if (autoPause && _autoPause.update(fix.speedMps, fix.ms)) {
      _pauseAt(fix.ms);
      return;
    }

    final pauseStart = _pauseStartMs;
    if (pauseStart != null) {
      final pauseMs = fix.ms - pauseStart < 0 ? 0 : fix.ms - pauseStart;
      final nonGapPause = restoreGapMs > 0 ? (pauseMs - restoreGapMs).clamp(0, pauseMs) : pauseMs;
      _pausedMs += nonGapPause;
      _pauseStartMs = null;
      _distance.reset();
      _distance.add(fix);
      return;
    }

    if (_distance.add(fix)) {
      _splits!.add(totalM: _distance.meters, ms: fix.ms);
    }
  }

  void addManualDistance(double meters) {
    if (_state != RecorderState.running || meters <= 0) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final ms = _lastMs == null || now > _lastMs! ? now : _lastMs! + 1;
    _lastMs = ms;
    _distance.seed(_distance.meters + meters);
    _splits?.add(totalM: _distance.meters, ms: ms);
  }

  void _addRoutePoint(GeoFix fix) {
    if (source == RunSource.manual) return;
    if (!_distance.trusts(fix)) return;
    if (_route.isNotEmpty && fix.ms <= _route.last.ms) return;
    _route.add(GeoPoint(fix.lat, fix.lon, fix.eleM, fix.ms));
  }

  void _pauseAt(int ms) {
    _state = RecorderState.paused;
    _pauseStartMs = ms;
    _syncSample();
  }

  void _resumeAt(int ms) {
    _pausedMs += ms - (_pauseStartMs ?? ms);
    _pauseStartMs = null;
    _distance.reset();
    _state = RecorderState.running;
    _syncSample();
  }
}
