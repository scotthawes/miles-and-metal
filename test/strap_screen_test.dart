import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_source.dart';
import 'package:gymmane/runs/ui/strap_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeTransport implements HrTransport {
  final _samples = StreamController<HrSample>.broadcast();
  final _drops = StreamController<Object>.broadcast();
  final _found = StreamController<HrDevice>.broadcast();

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
  Future<HrDevice?> connect({String? deviceId}) async => null;

  @override
  Future<void> disconnect() async {}

  void drop(String reason) => _drops.add(reason);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  testWidgets('a denied scan explains it and a scan failure names Bluetooth', (tester) async {
    final transport = FakeTransport();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: StrapScreen(transport: transport)),
    ));

    transport.drop('permission');
    await tester.pump();
    expect(find.text(t.hrStrapPermission), findsOneWidget);

    transport.drop('disconnected');
    await tester.pump();
    expect(find.text(t.hrStrapPermission), findsOneWidget, reason: 'a disconnect is not a scan failure');

    transport.drop('scan');
    await tester.pump();
    expect(find.text(t.hrStrapBluetoothOff), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
