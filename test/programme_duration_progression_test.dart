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

  ProgrammeSetup setupFor(RunDistanceGoal goal) => ProgrammeSetup(
        goalType: ProgrammeGoalType.running,
        runGoal: goal,
        level: ProgrammeLevel.beginner,
        currentWeeklyRunKm: 14,
        availableWeekdays: const {1, 2, 3, 5, 6, 7},
        familyId: 'research-80-20',
        startDate: DateTime(2026, 12, 28),
      );

  int longMinutesOf(GeneratedWeekPreview week) {
    final longs = [
      for (final s in week.sessions)
        if (s.title.contains('Long run')) s.estimatedMinutes,
    ];
    return longs.isEmpty ? 0 : longs.reduce((a, b) => a > b ? a : b);
  }

  test('the long run grows from week 1 to peak weeks (HM goal)', () {
    final result = fit.generateProgramme(setupFor(RunDistanceGoal.halfMarathon), now: DateTime(2026, 12, 28));
    final weeks = [for (final w in result.weeks) longMinutesOf(w)];

    expect(weeks.first, greaterThan(0), reason: 'week 1 has a long run: $weeks');
    final peak = weeks.reduce((a, b) => a > b ? a : b);
    expect(peak, greaterThan(weeks.first * 1.25),
        reason: 'long run scales up by peak weeks: $weeks');
    expect(result.programme.weeks.length, greaterThanOrEqualTo(8));
  });

  testWidgets('wizard preview shows the long run growing by peak week', (tester) async {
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

    await tester.ensureVisible(find.byKey(const ValueKey('wizard-preview')));
    await tester.tap(find.byKey(const ValueKey('wizard-preview')));
    await tester.pumpAndSettle();

    final growth = find.byKey(const ValueKey('wizard-long-run-growth'));
    expect(growth, findsOneWidget, reason: 'preview must show scaling, not just week-1 minutes');
    final text = tester.widget<Text>(growth).data ?? '';
    final m = RegExp(r'Long run (\d+) → (\d+) min').firstMatch(text);
    expect(m, isNotNull, reason: 'growth line format: $text');
    expect(int.parse(m!.group(2)!), greaterThan(int.parse(m.group(1)!)));
  });

  test('a marathon goal starts larger than general base at the same fitness', () {
    final base = fit.generateProgramme(setupFor(RunDistanceGoal.generalBase), now: DateTime(2026, 12, 28));
    final marathon = fit.generateProgramme(setupFor(RunDistanceGoal.marathon), now: DateTime(2026, 12, 28));

    double week1Km(GeneratedWeekPreview w) =>
        w.sessions.where((s) => s.kind == 'run').fold(0.0, (a, s) => a + s.estimatedMinutes);
    expect(week1Km(marathon.weeks.first.sessions.isEmpty ? marathon.weeks.first : marathon.weeks.first),
        greaterThan(week1Km(base.weeks.first)),
        reason: 'week-1 run minutes: marathon > generalBase at identical inputs');
  });

  test('every generated week has at least one session over 20 minutes by peak phase', () {
    final result = fit.generateProgramme(setupFor(RunDistanceGoal.halfMarathon), now: DateTime(2026, 12, 28));
    final peakWeeks = [
      for (final w in result.weeks)
        if (w.phase == 'Peak') w,
    ];
    expect(peakWeeks, isNotEmpty);
    for (final w in peakWeeks) {
      expect(longMinutesOf(w), greaterThan(20), reason: 'peak week ${w.weekIndex} long run: ${w.sessions.map((s) => s.title).toList()}');
    }
  });
}
