import 'dart:ui' show Tristate;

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
    required ProgrammeGoalType goal,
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

  test('focus=both (hybrid) schedules strength every week for 80/20', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid),
      now: DateTime(2026, 12, 28),
    );
    for (final w in r.weeks.take(3)) {
      expect(w.sessions.where((s) => s.kind == 'strength'), isNotEmpty,
          reason: 'week ${w.weekIndex + 1} contains lifts');
    }
    expect(strengthSlots(r), greaterThan(0));
  });

  test('focus=run-only schedules no strength at all', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.running),
      now: DateTime(2026, 12, 28),
    );
    expect(strengthSlots(r), 0);
    expect(r.routines, isEmpty);
  });

  test('run volume is essentially unchanged across focus choices', () {
    final both = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid),
      now: DateTime(2026, 12, 28),
    );
    final runOnly = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.running),
      now: DateTime(2026, 12, 28),
    );
    // Strength occupies days under the same available-days clamp, so the
    // weakest easy role may be swapped for a lift; peak run km stays within
    // 10% (measured 33.2 hybrid vs 31.4 run-only at HM/beginner/14 km).
    expect(peakRunKm(both), closeTo(peakRunKm(runOnly), peakRunKm(runOnly) * 0.1));
  });

  test('limited days clamp both-focus strength with a warning', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid, days: const {1, 3, 5, 6}),
      now: DateTime(2026, 12, 28),
    );
    expect(r.warnings.any((w) => w.contains('strength')), isTrue, reason: '${r.warnings}');
    for (final w in r.weeks) {
      expect(w.sessions.where((s) => s.kind == 'strength').length, lessThanOrEqualTo(1));
      expect(w.sessions.length, lessThanOrEqualTo(4));
    }
  });

  test('2Q hybrid keeps its level-based strength count (beginner=1)', () {
    final r = fit.generateProgramme(
      setupFor(goal: ProgrammeGoalType.hybrid, familyId: 'research-2q'),
      now: DateTime(2026, 12, 28),
    );
    final firstWeekStrength =
        r.weeks.first.sessions.where((s) => s.kind == 'strength').length;
    expect(firstWeekStrength, 1);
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

  testWidgets('80/20 wizard defaults focus to Both and has no lifts toggle', (tester) async {
    await pumpWizard(tester, 'research-80-20');

    expect(find.byKey(const ValueKey('wizard-maintenance-lifts')), findsNothing,
        reason: 'contents are fixed by focus, not a per-feature toggle');
    expect(find.byKey(const ValueKey('wizard-maintenance-lifts-fixed')), findsNothing);
    expect(tester.getSemantics(find.text('Both')).flagsCollection.isSelected, Tristate.isTrue,
        reason: '80/20 defaults to Both focus');

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsWidgets);
  });

  testWidgets('2Q wizard defaults to Running-only; switching to Both adds lifts', (tester) async {
    await pumpWizard(tester, 'research-2q');

    expect(tester.getSemantics(find.text('Running')).flagsCollection.isSelected, Tristate.isTrue,
        reason: 'pure-run family defaults to Running-only');

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('wizard-back-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Both'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Strength'), findsWidgets);
  });
}
