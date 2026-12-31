import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/runs/programmes/programme_generator.dart';
import 'package:gymmane/screens/programme_wizard_sheet.dart';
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
  });

  ProgrammeSetup setupFor({
    bool lifts = false,
    Set<int> days = const {1, 2, 3, 5, 6, 7},
    String familyId = 'research-80-20',
  }) =>
      ProgrammeSetup(
        goalType: ProgrammeGoalType.running,
        runGoal: RunDistanceGoal.halfMarathon,
        level: ProgrammeLevel.beginner,
        currentWeeklyRunKm: 14,
        availableWeekdays: days,
        familyId: familyId,
        maintenanceLifts: lifts,
        startDate: DateTime(2026, 12, 28),
      );

  int strengthSlots(ProgrammeGenerationResult r) => [
        for (final w in r.weeks)
          for (final s in w.sessions)
            if (s.kind == 'strength') s,
      ].length;

  double peakRunKm(ProgrammeGenerationResult r) =>
      r.weeks.map((w) => w.targetRunKm ?? 0).reduce((a, b) => a > b ? a : b);

  test('80/20 with maintenance lifts on schedules strength sessions', () {
    final r = fit.generateProgramme(setupFor(lifts: true), now: DateTime(2026, 12, 28));

    expect(strengthSlots(r), greaterThan(0), reason: 'catalogue promises up to two maintenance strength days');
    final firstWeekStrength =
        r.weeks.first.sessions.where((s) => s.kind == 'strength').length;
    expect(firstWeekStrength, inInclusiveRange(1, 2));
  });

  test('toggle off keeps the previous run-only plan for other families (regression guard)', () {
    final r = fit.generateProgramme(
      setupFor(lifts: false, familyId: 'research-2q'),
      now: DateTime(2026, 12, 28),
    );

    expect(strengthSlots(r), 0);
  });

  test('80/20 always includes strength, even with maintenanceLifts false', () {
    final r = fit.generateProgramme(setupFor(lifts: false), now: DateTime(2026, 12, 28));

    expect(strengthSlots(r), greaterThan(0),
        reason: 'mandatory for research-80-20 regardless of the opt-in flag');
  });

  test('run volume is unchanged by the lifts toggle', () {
    final on = fit.generateProgramme(setupFor(lifts: true), now: DateTime(2026, 12, 28));
    final off = fit.generateProgramme(setupFor(lifts: false), now: DateTime(2026, 12, 28));

    expect(peakRunKm(on), closeTo(peakRunKm(off), 0.5));
  });

  test('limited available days reduce strength with a warning, never overrun the week', () {
    // 4 available days; running roles take 3+ (HM beginner), so at most one
    // strength day fits — and the reduction must be warned about.
    final r = fit.generateProgramme(
      setupFor(lifts: true, days: const {1, 3, 5, 6}),
      now: DateTime(2026, 12, 28),
    );

    expect(r.warnings.any((w) => w.contains('strength')), isTrue,
        reason: 'warnings: ${r.warnings}');
    for (final w in r.weeks) {
      expect(w.sessions.length, lessThanOrEqualTo(4));
      expect(w.sessions.where((s) => s.kind == 'strength').length, lessThanOrEqualTo(1));
    }
  });

  testWidgets('wizard for 80/20 shows lifts as fixed contents (no toggle) and preview includes them', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final family = ProgrammeCatalogue.byId('research-80-20')!;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ProgrammeWizardSheet(
          family: family,
          initialGoalType: ProgrammeGoalType.running,
          initialRunGoal: RunDistanceGoal.halfMarathon,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('wizard-maintenance-lifts')), findsNothing,
        reason: '80/20 lifts are mandatory contents, not a choice');
    expect(find.byKey(const ValueKey('wizard-maintenance-lifts-fixed')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsWidgets, reason: 'preview includes mandatory lifts');
  });

  testWidgets('wizard for 2Q defaults lifts OFF with a working toggle', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final family = ProgrammeCatalogue.byId('research-2q')!;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ProgrammeWizardSheet(
          family: family,
          initialGoalType: ProgrammeGoalType.running,
          initialRunGoal: RunDistanceGoal.tenK,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('wizard-maintenance-lifts'));
    expect(toggle, findsOneWidget);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsNothing, reason: 'default off: run-only preview');

    await tester.tap(find.byKey(const ValueKey('wizard-back-edit')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsWidgets, reason: 'toggled on: lifts appear');
  });
}
