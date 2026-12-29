import 'dart:async';

import 'package:flutter/services.dart';

import '../model/run_session.dart';
import 'hr_source.dart';

class BleHrTransport implements HrTransport {
  BleHrTransport({MethodChannel? methods, EventChannel? events})
    : _methods = methods ?? const MethodChannel('gymmane/hr'),
      _events = events ?? const EventChannel('gymmane/hr/stream');

  final MethodChannel _methods;
  final EventChannel _events;

  final StreamController<HrSample> _samples = StreamController<HrSample>.broadcast();
  final StreamController<Object> _drops = StreamController<Object>.broadcast();
  final StreamController<HrDevice> _found = StreamController<HrDevice>.broadcast();
  final Map<String, HrDevice> _known = {};

  StreamSubscription<dynamic>? _sub;

  @override
  Stream<HrSample> get samples => _samples.stream;

  @override
  Stream<Object> get drops => _drops.stream;

  @override
  Stream<HrDevice> get found => _found.stream;

  @override
  Future<void> startScan() async {
    _listen();
    try {
      await _methods.invokeMethod<void>('scan');
    } on PlatformException {
      _drops.add('scan');
    } on MissingPluginException {
      _drops.add('scan');
    }
  }

  @override
  Future<void> stopScan() async {
    try {
      await _methods.invokeMethod<void>('stopScan');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  Future<HrDevice?> connect({String? deviceId}) async {
    _listen();
    try {
      final device = await _methods.invokeMapMethod<String, Object?>('connect', {'deviceId': deviceId});
      if (device == null) return null;
      final connected = HrDevice.fromJson(device);
      _known[connected.id] = connected;
      return connected;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> disconnect() async {
    try {
      await _methods.invokeMethod<void>('disconnect');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _samples.close();
    await _drops.close();
    await _found.close();
  }

  void _listen() {
    _sub ??= _events.receiveBroadcastStream().listen(_onEvent, onError: (Object error) => _drops.add(error));
  }

  void _onEvent(dynamic event) {
    if (event is! Map) return;
    final map = event.cast<Object?, Object?>();
    switch (map['event']) {
      case 'hr':
        final ms = map['ms'];
        final bpm = map['bpm'];
        if (ms is num && bpm is num) _samples.add(HrSample(ms.toInt(), bpm.toInt()));
      case 'found':
        final id = map['id'];
        if (id is String) {
          final device = HrDevice(
            id: id,
            name: map['name'] as String? ?? id,
            battery: (map['battery'] as num?)?.toInt(),
          );
          _known[id] = device;
          _found.add(device);
        }
      case 'battery':
        final id = map['id'];
        final battery = map['battery'];
        final known = id is String ? _known[id] : null;
        if (known != null && battery is num) {
          final device = HrDevice(id: known.id, name: known.name, battery: battery.toInt());
          _known[known.id] = device;
          _found.add(device);
        }
      case 'drop':
        _drops.add(map['reason'] ?? 'drop');
    }
  }
}
