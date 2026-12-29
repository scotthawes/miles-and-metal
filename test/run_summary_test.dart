import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/ui/run_summary_sheet.dart';
import 'package:gymmane/screens/start_sheet.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  RunSession run() => RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 6, 17, 18),
        end: DateTime.utc(2026, 11, 6, 17, 28),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Morning',
        elapsedSec: 600,
        movingSec: 480,
        distanceM: 2000,
        source: RunSource.gps,
      );

  Future<void> pumpSheet(WidgetTester tester, void Function(BuildContext) open) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

  testWidgets('the summary shows the distance and time it is saving',
      (tester) async {
    await pumpSheet(tester, (context) => showRunSummarySheet(context, run()));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('2.00 ${t.runKm}'), findsOneWidget);
    expect(find.text('8:00'), findsOneWidget);
    expect(find.byType(RunSummarySheet), findsOneWidget);
  });

  testWidgets('saving hands back the name the user typed', (tester) async {
    RunSummaryChoice? choice;
    await pumpSheet(tester, (context) async {
      choice = await showRunSummarySheet(context, run());
    });
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Evening easy');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();

    expect(choice, isNotNull);
    expect(choice!.discard, isFalse);
    expect(choice!.name, 'Evening easy');
  });

  testWidgets('discarding says so rather than saving', (tester) async {
    RunSummaryChoice? choice;
    await pumpSheet(tester, (context) async {
      choice = await showRunSummarySheet(context, run());
    });
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.discard));
    await tester.pumpAndSettle();

    expect(choice, isNotNull);
    expect(choice!.discard, isTrue);
  });

  testWidgets('starting a run closes the sheet that opened the setup sheet',
      (tester) async {
    fit.toggleDiscipline('run');
    await pumpSheet(tester, (context) => showStartSheet(context));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.runStartTitle));
    await tester.pumpAndSettle();
    expect(find.text(t.runTreadmill), findsOneWidget);

    await tester.tap(find.byType(PrimaryButton).last);
    await tester.pumpAndSettle();

    expect(find.text(t.runStartTitle), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(fit.route, 'run');
  });
}
