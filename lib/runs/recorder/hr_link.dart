import 'dart:async';

import '../model/run_session.dart';
import 'hr_source.dart';

class HrLink implements HrSource {
  HrLink({
    required this.transport,
    this.deviceId,
    this.connectTimeout = const Duration(seconds: 20),
    this.retryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 15),
      Duration(seconds: 30),
    ],
  });

  final HrTransport transport;
  final String? deviceId;
  final Duration connectTimeout;
  final List<Duration> retryDelays;

  final StreamController<HrSample> _samples = StreamController<HrSample>.broadcast();
  final StreamController<HrLinkState> _states = StreamController<HrLinkState>.broadcast();
  final StreamController<String> _failureEvents = StreamController<String>.broadcast();

  HrLinkState _state = HrLinkState.off;
  HrDevice? _device;
  StreamSubscription<HrSample>? _sampleSub;
  StreamSubscription<Object>? _dropSub;
  bool _stopped = false;
  int _failures = 0;
  String? _failure;
  bool _blocked = false;

  @override
  HrLinkState get state => _state;

  /// Why the last attempt stopped, when the platform reported a reason
  /// (a denied Bluetooth permission or an adapter that is off).
  String? get failure => _failure;

  Stream<String> get failures => _failureEvents.stream;

  @override
  HrDevice? get device => _device;

  @override
  Stream<HrSample> get samples => _samples.stream;

  @override
  Stream<HrLinkState> get states => _states.stream;

  @override
  Future<bool> connect() async {
    if (_state == HrLinkState.connected || _state == HrLinkState.searching) return true;
    _stopped = false;
    _failures = 0;
    _failure = null;
    _blocked = false;
    _listenDrops();
    return _attempt(reconnecting: false);
  }

  @override
  Future<void> disconnect() async {
    _stopped = true;
    _blocked = false;
    _failure = null;
    _unlisten();
    try {
      await transport.disconnect();
    } catch (_) {}
    _device = null;
    _failures = 0;
    _setState(HrLinkState.off);
  }

  Future<void> dispose() async {
    await disconnect();
    await _failureEvents.close();
    await _samples.close();
    await _states.close();
  }

  Future<bool> _attempt({required bool reconnecting}) async {
    if (_stopped) return false;
    if (_blocked) {
      _setState(HrLinkState.failed);
      return false;
    }
    _setState(reconnecting ? HrLinkState.reconnecting : HrLinkState.searching);
    HrDevice? device;
    try {
      device = await transport.connect(deviceId: deviceId).timeout(connectTimeout);
    } catch (_) {
      device = null;
    }
    if (_stopped) return false;
    if (_blocked) {
      _setState(HrLinkState.failed);
      return false;
    }
    if (device != null) {
      _device = device;
      _failures = 0;
      _failure = null;
      _listen();
      _setState(HrLinkState.connected);
      return true;
    }
    return _retry();
  }

  Future<bool> _retry() async {
    if (_stopped) return false;
    if (_blocked) {
      _setState(HrLinkState.failed);
      return false;
    }
    if (_failures >= retryDelays.length) {
      _setState(HrLinkState.failed);
      return false;
    }
    final wait = retryDelays[_failures++];
    _setState(HrLinkState.reconnecting);
    await Future<void>.delayed(wait);
    if (_stopped) return false;
    return _attempt(reconnecting: true);
  }

  void _listen() {
    _sampleSub ??= transport.samples.listen(_samples.add);
    _listenDrops();
  }

  void _listenDrops() {
    _dropSub ??= transport.drops.listen(_onDrop);
  }

  void _unlisten() {
    _sampleSub?.cancel();
    _dropSub?.cancel();
    _sampleSub = null;
    _dropSub = null;
  }

  void _onDrop(Object reason) {
    if (_stopped) return;
    if (_state != HrLinkState.connected) {
      final text = reason is String ? reason : 'drop';
      if (text == 'permission' || text == 'scan') {
        _blocked = true;
        _failure = text;
        if (!_failureEvents.isClosed) _failureEvents.add(text);
      }
      return;
    }
    _sampleSub?.cancel();
    _sampleSub = null;
    _failures = 0;
    _setState(HrLinkState.reconnecting);
    unawaited(_retry());
  }

  void _setState(HrLinkState next) {
    if (_state == next) return;
    _state = next;
    if (!_states.isClosed) _states.add(next);
  }
}
