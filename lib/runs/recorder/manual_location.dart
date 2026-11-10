import 'dart:async';

import 'location_source.dart';

class ManualLocation implements LocationSource {
  ManualLocation({this.interval = const Duration(seconds: 1)});

  final Duration interval;

  final StreamController<GeoFix> _controller = StreamController<GeoFix>.broadcast();
  Timer? _timer;

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {
    _timer ??= Timer.periodic(interval, (_) {
      _controller.add(GeoFix(
        lat: 0,
        lon: 0,
        ms: DateTime.now().millisecondsSinceEpoch,
        accuracyM: 0,
        speedMps: 0,
      ));
    });
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;
}
