import 'dart:async';

import 'package:flutter/services.dart';

import 'location_source.dart';

GeoFix? geoFixFromEvent(Object? event) {
  if (event is! Map) return null;
  final lat = event['lat'];
  final lon = event['lon'];
  final ms = event['ms'];
  if (lat is! num || lon is! num || ms is! num) return null;
  return GeoFix(
    lat: lat.toDouble(),
    lon: lon.toDouble(),
    ms: ms.toInt(),
    eleM: (event['ele'] as num?)?.toDouble(),
    accuracyM: (event['accuracy'] as num?)?.toDouble() ?? 0,
    speedMps: (event['speed'] as num?)?.toDouble(),
  );
}

class AndroidLocation implements LocationSource {
  AndroidLocation({MethodChannel? methods, EventChannel? events})
      : _methods = methods ?? const MethodChannel('gymmane/location'),
        _events = events ?? const EventChannel('gymmane/location/stream');

  final MethodChannel _methods;
  final EventChannel _events;

  StreamController<GeoFix>? _controller;
  StreamSubscription<dynamic>? _sub;
  bool _denied = false;

  @override
  bool get denied => _denied;

  @override
  Stream<GeoFix> get fixes => (_controller ??= StreamController<GeoFix>.broadcast()).stream;

  @override
  Future<void> start() async {
    final controller = _controller ??= StreamController<GeoFix>.broadcast();
    _sub ??= _events.receiveBroadcastStream().listen((event) {
      final fix = geoFixFromEvent(event);
      if (fix != null) controller.add(fix);
    });
    try {
      _denied = await _methods.invokeMethod<bool>('start') == false;
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  void setInterval(Duration interval) {
    unawaited(_sendInterval(interval));
  }

  Future<void> _sendInterval(Duration interval) async {
    try {
      await _methods.invokeMethod<void>('interval', {'ms': interval.inMilliseconds});
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _methods.invokeMethod<void>('stop');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}
