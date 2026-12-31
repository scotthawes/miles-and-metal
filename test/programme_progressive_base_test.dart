import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/programmes/programme_catalogue.dart';
import 'package:gymmane/runs/programmes/programme_generator.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
  });

  ProgrammeSetup setupFor(RunDistanceGoal goal, double currentKm) => ProgrammeSetup(
        goalType: ProgrammeGoalType.running,
        runGoal: goal,
        level: ProgrammeLevel.beginner,
        currentWeeklyRunKm: currentKm,
        availableWeekdays: const {1, 2, 3, 5, 6, 7},
        familyId: 'research-80-20',
        startDate: DateTime(2026, 12, 28),
      );

  double peakWeekKm(ProgrammeGenerationResult r) =>
      r.weeks.map((w) => w.targetRunKm ?? 0).reduce((a, b) => a > b ? a : b);

  // Long-run km from estimated minutes at the generator's default long-run
  // pace (380 s/km when no recent race pace is supplied).
  double peakLongKm(ProgrammeGenerationResult r) {
    var best = 0.0;
    for (final w in r.weeks) {
      for (final s in w.sessions) {
        if (s.kind == 'run' && s.title.contains('Long run')) {
          final km = s.estimatedMinutes * 60 / 380;
          if (km > best) best = km;
        }
      }
    }
    return best;
  }

  int longMinutes(GeneratedWeekPreview w) {
    final longs = [
      for (final s in w.sessions)
        if (s.title.contains('Long run')) s.estimatedMinutes,
    ];
    return longs.isEmpty ? 0 : longs.reduce((a, b) => a > b ? a : b);
  }

  test('HM beginner from 14 km/wk ramps to a >=30 km peak week with a >=10 km long run', () {
    final r = fit.generateProgramme(setupFor(RunDistanceGoal.halfMarathon, 14), now: DateTime(2026, 12, 28));

    expect(peakWeekKm(r), greaterThanOrEqualTo(30), reason: 'peak week total');
    expect(peakLongKm(r), greaterThanOrEqualTo(10), reason: 'peak long run');
    // Week 1 stays conservative (near current fitness x base factor).
    expect(r.weeks.first.targetRunKm, lessThan(20));
    // And it does ramp: peak long exceeds week-1 long.
    expect(longMinutes(r.weeks.lastWhere((w) => w.phase == 'Peak')), greaterThan(longMinutes(r.weeks.first)));
  });

  test('marathon beginner from 14 km/wk ramps to >=36 km peak week with >=16 km long run', () {
    final r = fit.generateProgramme(setupFor(RunDistanceGoal.marathon, 14), now: DateTime(2026, 12, 28));

    expect(peakWeekKm(r), greaterThanOrEqualTo(36));
    expect(peakLongKm(r), greaterThanOrEqualTo(16));
  });

  test('5k beginner from 10 km/wk ramps to a >=18 km peak week', () {
    final r = fit.generateProgramme(setupFor(RunDistanceGoal.fiveK, 10), now: DateTime(2026, 12, 28));

    expect(peakWeekKm(r), greaterThanOrEqualTo(18));
  });

  test('general base (no race goal) also ramps toward its table value', () {
    final r = fit.generateProgramme(setupFor(RunDistanceGoal.generalBase, 5), now: DateTime(2026, 12, 28));

    // Table 15 km (beginner); peak factor 1.12 -> ~16.8 km at table.
    expect(peakWeekKm(r), greaterThanOrEqualTo(15));
  });

  test('recovery cutback and taper weeks still exist under the ramp', () {
    final r = fit.generateProgramme(setupFor(RunDistanceGoal.marathon, 14), now: DateTime(2026, 12, 28));
    final phases = [for (final w in r.weeks) w.phase];

    expect(phases, contains('Recovery'));
    expect(phases.last, 'Taper');
    expect(r.weeks.last.targetRunKm, lessThan(peakWeekKm(r)));
  });
}
