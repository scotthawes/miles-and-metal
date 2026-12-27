import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/intervals/interval_names.dart';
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

IntervalTemplate session({
  required String id,
  required String name,
  RunSessionPurpose? purpose,
  String notes = '',
  StepTarget? target,
}) =>
    IntervalTemplate(
      id: id,
      name: name,
      purpose: purpose,
      notes: notes,
      blocks: [
        IntervalBlock(steps: [
          IntervalStep(kind: IntervalKind.work, seconds: 600, target: target),
        ]),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.voiceCoach = false;
    RunSetup.reset();
    setAppLanguage('en');
  });

  tearDown(RunSetup.reset);

  testWidgets('the run start sheet shows a selected session purpose, target and notes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    fit.saveIntervalTemplate(session(
      id: 'mp',
      name: 'Marathon cruise',
      purpose: RunSessionPurpose.marathonPace,
      notes: 'Keep the last 2 km controlled',
      target: const StepTarget(racePace: RacePace.mp),
    ));
    fit.saveIntervalTemplate(session(id: 'plain', name: 'Plain easy'));

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showRunStartSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    await tester.tap(find.text('Marathon cruise'));
    await tester.pump();
    expect(find.text('Marathon pace · MP'), findsOneWidget);
    expect(find.text('Keep the last 2 km controlled'), findsOneWidget);

    await tester.tap(find.text('Plain easy'));
    await tester.pump();
    expect(find.text('Marathon pace · MP'), findsNothing);
    expect(find.text('Keep the last 2 km controlled'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a live interval session shows its purpose, notes and per-step target', (tester) async {
    final location = FakeLocation();
    addTearDown(location.close);
    RunSetup.treadmill = true;
    RunSetup.interval = session(
      id: 'cruise',
      name: 'Cruise 4 x 6',
      purpose: RunSessionPurpose.threshold,
      notes: 'Stay controlled on the first rep',
      target: const StepTarget(effort: 'fast relaxed'),
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: RunScreen(location: location)),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(runSessionPurposeName(RunSessionPurpose.threshold).toUpperCase()), findsOneWidget);
    expect(find.text('Stay controlled on the first rep'), findsOneWidget);
    expect(find.text('${t.intervalWork} · fast relaxed'.toUpperCase()), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  });
}
