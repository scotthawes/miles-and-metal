import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/runs/ui/programme_today_card.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpCard(WidgetTester tester, DateTime now) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: SingleChildScrollView(child: ProgrammeTodayCard(now: now))),
    ));
    await settle(tester);
  }

  void addRunTemplate() {
    fit.saveIntervalTemplate(IntervalTemplate(
      id: 't-run',
      name: 'Easy + strides',
      purpose: RunSessionPurpose.easy,
      blocks: const [
        IntervalBlock(steps: [
          IntervalStep(kind: IntervalKind.work, seconds: 1800, target: StepTarget(racePace: RacePace.easy)),
        ]),
      ],
    ));
  }

  testWidgets('with no programme, Today offers programme signup', (tester) async {
    await pumpCard(tester, DateTime(2026, 12, 30, 9));

    expect(find.byKey(const ValueKey('programme-signup-cta')), findsOneWidget);
    expect(find.textContaining('No programmes yet'), findsOneWidget);

    final depthBefore = fit.routeDepth;
    await tester.tap(find.byKey(const ValueKey('programme-signup-cta')));
    await settle(tester);
    expect(fit.routeDepth, greaterThan(depthBefore),
        reason: 'the CTA pushes the programmes route where the wizard lives');
  });

  testWidgets('active programme card shows week of total, goal, event countdown, next sessions', (tester) async {
    addRunTemplate();
    final programme = Programme(
      id: 'p-half',
      name: 'Half marathon block',
      goal: 'Half marathon',
      startDate: DateTime(2026, 12, 28), // Monday
      setup: {'eventDate': '2027-03-07'},
      weeks: const [
        ProgrammeWeek(phase: 'Base', days: {
          1: [ProgrammeSlot.run('t-run')],
          3: [ProgrammeSlot.run('t-run')],
        }),
        ProgrammeWeek(phase: 'Build', days: {
          1: [ProgrammeSlot.run('t-run')],
          6: [ProgrammeSlot.run('t-run')],
        }),
      ],
    );
    fit.saveProgramme(programme);
    fit.setActiveProgramme('p-half');

    // Wednesday of week 1.
    await pumpCard(tester, DateTime(2026, 12, 30, 9));

    expect(find.text('Half marathon block'), findsOneWidget);
    expect(find.textContaining('Week 1 of 2'), findsOneWidget);
    expect(find.textContaining('Base'), findsWidgets);
    expect(find.textContaining('Half marathon'), findsWidgets);
    expect(find.textContaining('Event on'), findsOneWidget);
    expect(find.textContaining('weeks to go'), findsOneWidget);

    // Next session after today (Wed Dec 30) is Monday Jan 4 (week 2).
    expect(find.byKey(const ValueKey('programme-next-sessions')), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-next-0')), findsOneWidget);
    expect(find.textContaining('Jan 4'), findsOneWidget);
    expect(find.textContaining('Easy + strides'), findsWidgets);
  });

  testWidgets('a programme that starts later still shows on Today with its start date and first sessions', (tester) async {
    addRunTemplate();
    final programme = Programme(
      id: 'p-future',
      name: 'Future block',
      startDate: DateTime(2027, 1, 4), // Monday
      weeks: const [
        ProgrammeWeek(phase: 'Base', days: {
          1: [ProgrammeSlot.run('t-run')],
          3: [ProgrammeSlot.run('t-run')],
        }),
      ],
    );
    fit.saveProgramme(programme);
    fit.setActiveProgramme('p-future');

    await pumpCard(tester, DateTime(2026, 12, 30, 9));

    expect(find.text('Future block'), findsOneWidget);
    expect(find.textContaining('Starts'), findsOneWidget);
    expect(find.byKey(const ValueKey('programme-next-0')), findsOneWidget);
    expect(find.textContaining('Jan 4'), findsWidgets);
    expect(find.byKey(const ValueKey('programme-signup-cta')), findsNothing);
  });
}
