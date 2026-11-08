import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/run_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('gymmane/run');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    RunService.onAction = null;
  });

  test('starting hands the platform the labels and the first detail', () async {
    await RunService.start(
      title: 'RUN · Base',
      detail: '0.00 km · 0:00',
      pause: 'PAUSE',
      resume: 'RESUME',
      lap: 'LAP',
      stop: 'HOLD TO STOP',
    );

    expect(calls.single.method, 'start');
    expect(calls.single.arguments, {
      'title': 'RUN · Base',
      'detail': '0.00 km · 0:00',
      'pause': 'PAUSE',
      'resume': 'RESUME',
      'lap': 'LAP',
      'stop': 'HOLD TO STOP',
      'paused': false,
    });
  });

  test('updating carries the detail, the paused state and the lap label', () async {
    await RunService.update(detail: '1.24 km · 6:40', paused: true, lap: '');

    expect(calls.single.method, 'update');
    expect(calls.single.arguments, {'detail': '1.24 km · 6:40', 'paused': true, 'lap': ''});
  });

  test('stopping reaches the platform', () async {
    await RunService.stop();

    expect(calls.single.method, 'stop');
  });

  test('an action from the notification comes back to the run', () async {
    final actions = <String>[];
    RunService.onAction = actions.add;
    await RunService.start(
      title: 'RUN',
      detail: '',
      pause: 'PAUSE',
      resume: 'RESUME',
      lap: 'LAP',
      stop: 'STOP',
    );

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      'gymmane/run',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('action', 'resume')),
      (_) {},
    );

    expect(actions, ['resume']);
  });

  test('a lap from the notification comes back to the run', () async {
    final actions = <String>[];
    RunService.onAction = actions.add;
    await RunService.start(
      title: 'RUN',
      detail: '',
      pause: 'PAUSE',
      resume: 'RESUME',
      lap: 'LAP',
      stop: 'STOP',
    );

    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      'gymmane/run',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('action', 'lap')),
      (_) {},
    );

    expect(actions, ['lap']);
  });
}
