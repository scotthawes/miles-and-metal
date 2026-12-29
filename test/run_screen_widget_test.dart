import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/recorder/location_source.dart';
import 'package:gymmane/runs/ui/run_screen.dart';
import 'package:gymmane/runs/ui/run_start_sheet.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeLocation implements LocationSource {
  final _controller = StreamController<GeoFix>.broadcast(sync: true);

  @override
  Stream<GeoFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {
    _controller.add(GeoFix(
      lat: 51.5,
      lon: -0.12,
      ms: 1762349523000,
      accuracyM: 5,
      speedMps: 2.8,
    ));
  }

  @override
  Future<void> stop() async {}

  @override
  void setInterval(Duration interval) {}

  @override
  bool get denied => false;

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.voiceCoach = false;
    RunSetup.reset();
    RunSetup.treadmill = true;
    setAppLanguage('en');
  });

  tearDown(RunSetup.reset);

  testWidgets('a treadmill run shows live stats, manual splits and pause/resume', (tester) async {
    final location = FakeLocation();
    addTearDown(location.close);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: RunScreen(location: location)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('0.00 ${t.runKm}'), findsOneWidget);
    expect(find.text('+1.0 ${t.runKm}'), findsOneWidget);

    await tester.tap(find.text('+1.0 ${t.runKm}'));
    await tester.pump();
    await tester.tap(find.text('+1.0 ${t.runKm}'));
    await tester.pump();

    expect(find.text('2.00 ${t.runKm}'), findsOneWidget);
    expect(find.text('1.00 ${t.runKm}'), findsNWidgets(2));

    await tester.tap(find.text(t.runPause));
    await tester.pump();
    expect(find.text(t.runResume), findsOneWidget);

    await tester.tap(find.text(t.runResume));
    await tester.pump();
    expect(find.text(t.runPause), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  });
}
