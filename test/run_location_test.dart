import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/recorder/android_location.dart';
import 'package:gymmane/runs/recorder/location_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methods = MethodChannel('gymmane/location');
  const events = 'gymmane/location/stream';

  void platform({List<String>? calls}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      methods,
      (call) async {
        calls?.add(call.method);
        return call.method == 'start' ? true : null;
      },
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, null));
  }

  Future<void> push(Map<String, Object?> event) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      events,
      const StandardMethodCodec().encodeSuccessEnvelope(event),
      (_) {},
    );
  }

  test('a platform location becomes a fix with its accuracy and speed', () {
    final fix = geoFixFromEvent({
      'lat': 51.5,
      'lon': -0.12,
      'ms': 1762349523000,
      'ele': 10.5,
      'accuracy': 4.0,
      'speed': 2.9,
    });

    expect(fix, isA<GeoFix>());
    expect(fix!.lat, 51.5);
    expect(fix.lon, -0.12);
    expect(fix.ms, 1762349523000);
    expect(fix.eleM, 10.5);
    expect(fix.accuracyM, 4.0);
    expect(fix.speedMps, 2.9);
  });

  test('an event without a position is not a fix', () {
    expect(geoFixFromEvent({'lat': 51.5}), isNull);
    expect(geoFixFromEvent('nonsense'), isNull);
  });

  test('start and stop reach the platform channel', () async {
    final calls = <String>[];
    platform(calls: calls);
    final source = AndroidLocation();

    await source.start();
    await source.stop();

    expect(calls, ['start', 'stop']);
    expect(source.denied, isFalse);
  });

  test('the wanted sampling interval reaches the platform', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      methods,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, null));
    final source = AndroidLocation();

    source.setInterval(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);

    expect(calls.single.method, 'interval');
    expect(calls.single.arguments, {'ms': 2000});
  });

  test('a denied start is remembered so the run can offer settings', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      methods,
      (call) async => call.method == 'start' ? false : null,
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, null));
    final source = AndroidLocation();

    await source.start();

    expect(source.denied, isTrue);
  });

  test('a streamed location reaches the fixes stream', () async {
    platform();
    final source = AndroidLocation();
    final seen = <GeoFix>[];
    source.fixes.listen(seen.add);

    await source.start();
    await push({
      'lat': 51.5,
      'lon': -0.12,
      'ms': 1762349523000,
      'accuracy': 4.0,
      'speed': 2.9,
    });
    await Future<void>.delayed(Duration.zero);

    expect(seen.single.lat, 51.5);
    expect(seen.single.speedMps, 2.9);
  });
}
