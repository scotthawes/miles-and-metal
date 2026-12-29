import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/ui/interval_builder_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showIntervalBuilder(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('an empty list says so and a new template saves', (tester) async {
    await open(tester);

    expect(find.text(t.intervalEmpty), findsOneWidget);

    await tester.tap(find.text(t.intervalNew));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.enterText(find.byKey(const Key('interval-name')), '4 x 4');
    await tester.ensureVisible(find.text(t.save));
    await tester.pump();
    await tester.tap(find.text(t.save));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(fit.intervalTemplates, hasLength(1));
    expect(fit.intervalTemplates.single.name, '4 x 4');
    expect(fit.intervalTemplates.single.steps, isNotEmpty);
    expect(find.text('4 x 4'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a template without a name is not saved', (tester) async {
    await open(tester);

    await tester.tap(find.text(t.intervalNew));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.ensureVisible(find.text(t.save));
    await tester.pump();
    await tester.tap(find.text(t.save));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(fit.intervalTemplates, isEmpty);
    expect(find.byKey(const Key('interval-name')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a saved template can be deleted', (tester) async {
    await open(tester);
    await tester.tap(find.text(t.intervalNew));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.enterText(find.byKey(const Key('interval-name')), 'Tempo');
    await tester.ensureVisible(find.text(t.save));
    await tester.pump();
    await tester.tap(find.text(t.save));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    await tester.tap(find.byIcon(PhosphorIconsRegular.trash).last);
    await tester.pump(const Duration(milliseconds: 100));

    expect(fit.intervalTemplates, isEmpty);
    expect(find.text(t.intervalEmpty), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('purpose, notes and a step target are saved from the editor', (tester) async {
    await open(tester);
    await tester.tap(find.text(t.intervalNew));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.enterText(find.byKey(const Key('interval-name')), 'Cruise');
    await tester.enterText(find.byKey(const Key('interval-notes')), 'Stay controlled');
    await tester.tap(find.text(t.runPurposeTest));
    await tester.pump();
    await tester.ensureVisible(find.text(t.runPaceStrides));
    await tester.pump();
    await tester.tap(find.text(t.runPaceStrides));
    await tester.pump();
    await tester.ensureVisible(find.text(t.save));
    await tester.pump();
    await tester.tap(find.text(t.save));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    final saved = fit.intervalTemplates.single;
    expect(saved.purpose, RunSessionPurpose.test);
    expect(saved.notes, 'Stay controlled');
    expect(saved.steps.first.target, const StepTarget(racePace: RacePace.strides));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
