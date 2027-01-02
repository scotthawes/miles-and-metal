import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/runs/programmes/programme_generator.dart';
import 'package:gymmane/runs/programmes/programme_warnings.dart';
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
    ProgrammeGoalType goal = ProgrammeGoalType.running,
    Set<int> days = const {1, 2, 3, 5, 6, 7},
    String familyId = 'research-80-20',
  }) =>
      ProgrammeSetup(
        goalType: goal,
        runGoal: RunDistanceGoal.halfMarathon,
        level: ProgrammeLevel.beginner,
        currentWeeklyRunKm: 14,
        availableWeekdays: days,
        familyId: familyId,
        startDate: DateTime(2026, 12, 28),
      );

  int strengthSlots(ProgrammeGenerationResult r) => [
        for (final w in r.weeks)
          for (final s in w.sessions)
            if (s.kind == 'strength') s,
      ].length;

  double peakRunKm(ProgrammeGenerationResult r) =>
      r.weeks.map((w) => w.targetRunKm ?? 0).reduce((a, b) => a > b ? a : b);

  test('80/20 always includes strength, whatever goalType says', () {
    for (final goal in [ProgrammeGoalType.running, ProgrammeGoalType.hybrid]) {
      final r = fit.generateProgramme(setupFor(goal: goal), now: DateTime(2026, 12, 28));
      expect(strengthSlots(r), greaterThan(0), reason: '$goal');
      final firstWeek = r.weeks.first.sessions.where((s) => s.kind == 'strength').length;
      expect(firstWeek, 2, reason: '$goal week 1 lifts (6 available days)');
    }
  });

  test('pure-run families never include strength', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid, familyId: 'research-2q'),
      now: DateTime(2026, 12, 28),
    );
    expect(strengthSlots(r), 0, reason: '2Q definition is run-only');
    expect(r.routines, isEmpty);
  });

  test('3Q2L (hybrid family) includes strength by definition', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.running, familyId: 'research-3q2l'),
      now: DateTime(2026, 12, 28),
    );
    expect(r.weeks.first.sessions.where((s) => s.kind == 'strength').length, 2);
  });

  test('contents cannot be opted out of: identical plans across goalType values', () {
    final a = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.running),
      now: DateTime(2026, 12, 28),
    );
    final b = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid),
      now: DateTime(2026, 12, 28),
    );
    // Week counts differ by goalType (hybrid defaults shorter), so compare
    // per-week contents and peak run volume rather than slot totals.
    int firstWeekStrength(ProgrammeGenerationResult r) =>
        r.weeks.first.sessions.where((s) => s.kind == 'strength').length;
    expect(firstWeekStrength(a), firstWeekStrength(b));
    expect(peakRunKm(a), closeTo(peakRunKm(b), peakRunKm(b) * 0.1));
  });

  test('limited days clamp mandatory strength with a warning', () {
    final r = fit.generateProgramme(
      setupFor(days: const {1, 3, 5, 6}),
      now: DateTime(2026, 12, 28),
    );
    const reductionCodes = {
      ProgrammeWarningCode.strengthReducedFromTo,
      ProgrammeWarningCode.strengthReducedTo,
    };
    expect(r.warnings.any((w) => reductionCodes.contains(w.code)), isTrue,
        reason: '${r.warnings.map((w) => w.code)}');
    for (final w in r.weeks) {
      expect(w.sessions.where((s) => s.kind == 'strength').length, lessThanOrEqualTo(1));
      expect(w.sessions.length, lessThanOrEqualTo(4));
    }
  });

  Future<void> pumpWizard(WidgetTester tester, String familyId) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ProgrammeWizardSheet(
          family: ProgrammeCatalogue.byId(familyId)!,
          initialGoalType: ProgrammeGoalType.running,
          initialRunGoal: RunDistanceGoal.halfMarathon,
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('wizard has no focus/toggle/days options; level+goal only, preview includes lifts for 80/20',
      (tester) async {
    await pumpWizard(tester, 'research-80-20');

    expect(find.byKey(const ValueKey('wizard-maintenance-lifts')), findsNothing,
        reason: 'no lifts toggle exists any more');
    expect(find.byKey(const ValueKey('wizard-maintenance-lifts-fixed')), findsNothing);
    expect(find.byKey(const ValueKey('wizard-goal-running')), findsNothing,
        reason: 'no Running/Both focus question');
    expect(find.byKey(const ValueKey('wizard-days-4')), findsNothing,
        reason: 'no days-per-week picker');
    expect(find.byKey(const ValueKey('wizard-more-toggle')), findsNothing,
        reason: 'no more-options panel with content choices');
    expect(find.byKey(const ValueKey('wizard-level-beginner')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-distance-halfMarathon')), findsOneWidget);

    expect(find.byKey(const ValueKey('wizard-focus-contents')), findsOneWidget,
        reason: 'fixed contents are stated in setup, not offered as a choice');

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsWidgets, reason: 'preview includes mandatory lifts');
    expect(find.textContaining('lifts per week'), findsNothing,
        reason: 'no fixed weekly lifts count is promised anywhere');
    expect(find.textContaining('2 lifts'), findsNothing);
    expect(find.textContaining('Strength A'), findsWidgets,
        reason: 'actual generated strength sessions are listed');
  });

  testWidgets('2Q wizard preview is run-only (family definition)', (tester) async {
    await pumpWizard(tester, 'research-2q');

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsNothing);
  });
}
