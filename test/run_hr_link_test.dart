import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_link.dart';
import 'package:gymmane/runs/recorder/hr_source.dart';

class FakeTransport implements HrTransport {
  final StreamController<HrSample> _samples = StreamController<HrSample>.broadcast();
  final StreamController<Object> _drops = StreamController<Object>.broadcast();
  final StreamController<HrDevice> _found = StreamController<HrDevice>.broadcast();

  bool succeed = true;
  int connects = 0;
  int disconnects = 0;

  @override
  Stream<HrSample> get samples => _samples.stream;

  @override
  Stream<Object> get drops => _drops.stream;

  @override
  Stream<HrDevice> get found => _found.stream;

  @override
  Future<void> startScan() async {}

  @override
  Future<void> stopScan() async {}

  @override
  Future<HrDevice?> connect({String? deviceId}) async {
    connects++;
    if (!succeed) return null;
    return HrDevice(id: deviceId ?? 'AA:BB', name: 'Polar H10', battery: 82);
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
  }

  void beat(int ms, int bpm) => _samples.add(HrSample(ms, bpm));

  void drop([String reason = 'lost']) => _drops.add(reason);
}

void main() {
  late FakeTransport transport;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() => transport = FakeTransport());

  HrLink link() => HrLink(transport: transport, retryDelays: const [Duration(milliseconds: 5)]);

  test('a strap that connects walks searching to connected', () async {
    final hr = link();
    final states = <HrLinkState>[];
    hr.states.listen(states.add);

    expect(await hr.connect(), isTrue);
    await settle();

    expect(hr.state, HrLinkState.connected);
    expect(hr.device?.name, 'Polar H10');
    expect(hr.device?.battery, 82);
    expect(states, [HrLinkState.searching, HrLinkState.connected]);
  });

  test('a failed first attempt retries before the user gives up', () async {
    transport.succeed = false;
    final hr = link();
    final states = <HrLinkState>[];
    hr.states.listen(states.add);

    final pending = hr.connect();
    await settle();
    transport.succeed = true;

    expect(await pending, isTrue);
    await settle();

    expect(hr.state, HrLinkState.connected);
    expect(states, [HrLinkState.searching, HrLinkState.reconnecting, HrLinkState.connected]);
  });

  test('a strap that never answers gives up as failed', () async {
    transport.succeed = false;
    final hr = HrLink(transport: transport, retryDelays: const [Duration.zero]);

    expect(await hr.connect(), isFalse);
    await settle();

    expect(hr.state, HrLinkState.failed);
  });

  test('a drop reconnects without the user asking', () async {
    final hr = link();
    await hr.connect();
    await settle();
    final beats = <HrSample>[];
    hr.samples.listen(beats.add);

    transport.drop();
    await settle();
    expect(hr.state, HrLinkState.reconnecting);

    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(hr.state, HrLinkState.connected);

    transport.beat(1000, 140);
    await settle();
    expect(beats.single.bpm, 140);
  });

  test('a permission drop while connecting fails once with the reason', () async {
    transport.succeed = false;
    final hr = HrLink(
      transport: transport,
      connectTimeout: const Duration(milliseconds: 20),
      retryDelays: const [Duration(milliseconds: 20), Duration(milliseconds: 20)],
    );
    final reasons = <String>[];
    hr.failures.listen(reasons.add);

    final pending = hr.connect();
    await settle();
    transport.drop('permission');

    expect(await pending, isFalse);
    await settle();
    expect(hr.state, HrLinkState.failed);
    expect(hr.failure, 'permission');
    expect(reasons, ['permission']);
    expect(transport.connects, 1, reason: 'no further attempt starts after the permission drop');
  });

  test('a scan drop while connecting fails with the bluetooth reason', () async {
    transport.succeed = false;
    final hr = HrLink(
      transport: transport,
      connectTimeout: const Duration(milliseconds: 20),
      retryDelays: const [Duration(milliseconds: 20), Duration(milliseconds: 20)],
    );
    final reasons = <String>[];
    hr.failures.listen(reasons.add);

    final pending = hr.connect();
    await settle();
    transport.drop('scan');

    expect(await pending, isFalse);
    await settle();
    expect(hr.state, HrLinkState.failed);
    expect(hr.failure, 'scan');
    expect(reasons, ['scan']);
  });

  test('a later successful connect clears the failure reason', () async {
    transport.succeed = false;
    final hr = HrLink(transport: transport, retryDelays: const [Duration(milliseconds: 20)]);
    final pending = hr.connect();
    await settle();
    transport.drop('permission');
    expect(await pending, isFalse);
    await settle();
    expect(hr.failure, 'permission');

    transport.succeed = true;
    expect(await hr.connect(), isTrue);
    await settle();
    expect(hr.state, HrLinkState.connected);
    expect(hr.failure, isNull);
  });

  test('disconnecting goes quiet and off', () async {
    final hr = link();
    await hr.connect();
    await settle();

    await hr.disconnect();

    expect(hr.state, HrLinkState.off);
    expect(transport.disconnects, 1);
  });

  test('two connects in a row do not open a second link', () async {
    final hr = link();
    expect(await hr.connect(), isTrue);
    expect(await hr.connect(), isTrue);

    expect(transport.connects, 1);
  });
}
