import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/activity_entry.dart';
import 'package:gymmane/log/training_load.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/progression/adaptive.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/store/run_store.dart';

CardioEntry runOn(DateTime day, {int minutes = 60, int? avgHr}) => CardioEntry(
  RunSummary(
    id: 'r-${day.millisecondsSinceEpoch}-$minutes-${avgHr ?? 0}',
    start: day.add(const Duration(hours: 7)),
    sport: RunSport.run,
    type: RunType.base,
    name: 'run',
    distanceM: 10000,
    movingSec: minutes * 60,
    avgHr: avgHr,
  ),
);

StrengthEntry liftOn(DateTime day, {int minutes = 60, int? hrAvg}) {
  final session = LoggedSession(
    day.add(Duration(minutes: minutes + 60)),
    minutes * 60,
    const [],
    hrAvg: hrAvg,
  );
  return StrengthEntry(session);
}

List<ActivityEntry> dailyRuns(DateTime first, int days, {int minutes = 60}) => [
  for (var i = 0; i < days; i++) runOn(first.add(Duration(days: i)), minutes: minutes),
];

void main() {
  const maxHr = 190;
  const restingHr = 60;
  final start = DateTime(2026, 1, 5);

  group('activity load', () {
    test('a recorded average heart rate weights the minutes by heart-rate reserve', () {
      final easy = activityLoad(
        runOn(start, avgHr: restingHr),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      final hard = activityLoad(
        runOn(start, avgHr: maxHr),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      final mid = activityLoad(runOn(start, avgHr: 125), maxHr: maxHr, restingHr: restingHr);
      expect(easy, 0);
      expect(mid, closeTo(60 * 0.5, 0.001));
      expect(hard, closeTo(60, 0.001));
    });

    test('heart rates outside the reserve clamp instead of going negative or over one', () {
      expect(activityLoad(runOn(start, avgHr: 40), maxHr: maxHr, restingHr: restingHr), 0);
      expect(activityLoad(runOn(start, avgHr: 220), maxHr: maxHr, restingHr: restingHr), closeTo(60, 0.001));
    });

    test('without a heart rate the stated default intensity applies', () {
      expect(
        activityLoad(runOn(start), maxHr: maxHr, restingHr: restingHr),
        closeTo(60 * TrainingLoad.hrLessIntensity, 0.001),
      );
      expect(TrainingLoad.hrLessIntensity, inInclusiveRange(0.5, 0.9));
    });

    test('a strength session loads by the same rule as a run', () {
      final lift = activityLoad(liftOn(start, minutes: 30, hrAvg: 125), maxHr: maxHr, restingHr: restingHr);
      final run = activityLoad(runOn(start, minutes: 30, avgHr: 125), maxHr: maxHr, restingHr: restingHr);
      expect(lift, closeTo(run, 0.001));
    });

    test('no duration means no load', () {
      expect(activityLoad(runOn(start, minutes: 0), maxHr: maxHr, restingHr: restingHr), 0);
    });
  });

  group('series', () {
    test('no activities, no series', () {
      final load = trainingLoadOf(const [], through: start, maxHr: maxHr, restingHr: restingHr);
      expect(load.days, isEmpty);
      expect(load.latest, isNull);
      expect(load.present, isFalse);
      expect(load.weeklyLoad, 0);
      expect(load.spiked, isFalse);
      expect(load.stale, isFalse);
    });

    test('every calendar day appears, rests included, up to the through day', () {
      final load = trainingLoadOf(
        [runOn(start), runOn(start.add(const Duration(days: 3)))],
        through: start.add(const Duration(days: 4)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.days, hasLength(5));
      expect(load.days[1].load, 0);
      expect(load.days[3].load, greaterThan(0));
      expect(load.days.last.day, start.add(const Duration(days: 4)));
    });

    test('activities after the through day are ignored', () {
      final load = trainingLoadOf(
        [runOn(start.add(const Duration(days: 9)))],
        through: start,
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.present, isFalse);
    });

    test('two activities on one day add up', () {
      final load = trainingLoadOf(
        [runOn(start, minutes: 30), liftOn(start, minutes: 30)],
        through: start,
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.days.single.load, closeTo(60 * TrainingLoad.hrLessIntensity, 0.001));
    });

    test('fitness and fatigue are exponentially weighted, form is yesterday fitness minus fatigue', () {
      final k42 = 1 - math.exp(-1 / 42);
      final k7 = 1 - math.exp(-1 / 7);
      final hard = 60 * TrainingLoad.hrLessIntensity;
      final easy = 30 * TrainingLoad.hrLessIntensity;
      final load = trainingLoadOf(
        [runOn(start, minutes: 60), runOn(start.add(const Duration(days: 1)), minutes: 30)],
        through: start.add(const Duration(days: 2)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      final first = load.days[0];
      expect(first.ctl, closeTo(hard, 0.001));
      expect(first.atl, closeTo(hard, 0.001));
      expect(first.tsb, 0);
      final second = load.days[1];
      expect(second.tsb, closeTo(first.ctl - first.atl, 0.001));
      expect(second.atl, closeTo(hard + (easy - hard) * k7, 0.001));
      expect(second.ctl, closeTo(hard + (easy - hard) * k42, 0.001));
      final rest = load.days[2];
      expect(rest.load, 0);
      expect(rest.tsb, closeTo(second.ctl - second.atl, 0.001));
      expect(rest.atl, closeTo(second.atl + (0 - second.atl) * k7, 0.001));
      expect(rest.ctl, closeTo(second.ctl + (0 - second.ctl) * k42, 0.001));
    });

    test('rest days decay both fitness and fatigue toward zero', () {
      final load = trainingLoadOf(
        dailyRuns(start, 30),
        through: start.add(const Duration(days: 44)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      final trained = load.days[29];
      expect(load.latest!.ctl, lessThan(trained.ctl));
      expect(load.latest!.atl, lessThan(trained.atl));
      expect(load.latest!.load, 0);
    });

    test('steady training settles fitness and fatigue near the daily load', () {
      final load = trainingLoadOf(
        dailyRuns(start, 180),
        through: start.add(const Duration(days: 179)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      final dayLoad = 60 * TrainingLoad.hrLessIntensity;
      expect(load.latest!.ctl, closeTo(dayLoad, 2));
      expect(load.latest!.atl, closeTo(dayLoad, 2));
      expect(load.latest!.tsb, closeTo(0, 2));
    });

    test('weekly load sums the last seven days including today', () {
      final load = trainingLoadOf(
        dailyRuns(start, 10, minutes: 10),
        through: start.add(const Duration(days: 9)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.weeklyLoad, closeTo(7 * 10 * TrainingLoad.hrLessIntensity, 0.001));
    });
  });

  group('flags', () {
    test('a sudden jump after a month of steady training is a spike', () {
      final steady = dailyRuns(start, 35, minutes: 30);
      final jump = [for (var i = 35; i < 42; i++) runOn(start.add(Duration(days: i)), minutes: 150)];
      final load = trainingLoadOf(
        [...steady, ...jump],
        through: start.add(const Duration(days: 41)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.acuteChronic, greaterThan(TrainingLoad.spikeRatio));
      expect(load.spiked, isTrue);
    });

    test('steady training is not a spike', () {
      final load = trainingLoadOf(
        dailyRuns(start, 60, minutes: 30),
        through: start.add(const Duration(days: 59)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.spiked, isFalse);
    });

    test('a new user is never flagged for spiking on week one noise', () {
      final load = trainingLoadOf(
        [runOn(start, minutes: 10), runOn(start.add(const Duration(days: 1)), minutes: 180)],
        through: start.add(const Duration(days: 1)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.spiked, isFalse);
    });

    test('a week with nothing trained after training is stale', () {
      final load = trainingLoadOf(
        dailyRuns(start, 14),
        through: start.add(const Duration(days: 21)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.stale, isTrue);
      expect(load.weeklyLoad, 0);
    });

    test('training this week is not stale', () {
      final load = trainingLoadOf(
        dailyRuns(start, 14),
        through: start.add(const Duration(days: 15)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.stale, isFalse);
    });

    test('a taper is neither a spike nor stale', () {
      final build = dailyRuns(start, 60, minutes: 60);
      final taper = [for (var i = 60; i < 67; i++) runOn(start.add(Duration(days: i)), minutes: 20)];
      final load = trainingLoadOf(
        [...build, ...taper],
        through: start.add(const Duration(days: 66)),
        maxHr: maxHr,
        restingHr: restingHr,
      );
      expect(load.spiked, isFalse);
      expect(load.stale, isFalse);
      expect(load.latest!.tsb, greaterThan(0));
    });
  });

  group('injury back-off', () {
    final flagged = DateTime(2026, 1, 5);
    final backOff = InjuryBackOff(startDay: flagged);

    test('the first week cuts run volume in half', () {
      expect(backOff.scaleOn(flagged), 0.5);
      expect(backOff.scaleOn(flagged.add(const Duration(days: 6))), 0.5);
      expect(backOff.activeOn(flagged), isTrue);
    });

    test('the second and third weeks restore in steps', () {
      expect(backOff.scaleOn(flagged.add(const Duration(days: 7))), 0.7);
      expect(backOff.scaleOn(flagged.add(const Duration(days: 13))), 0.7);
      expect(backOff.scaleOn(flagged.add(const Duration(days: 14))), 0.85);
      expect(backOff.scaleOn(flagged.add(const Duration(days: 20))), 0.85);
    });

    test('after three weeks the volume is fully restored', () {
      expect(backOff.scaleOn(flagged.add(const Duration(days: 21))), 1);
      expect(backOff.scaleOn(flagged.add(const Duration(days: 90))), 1);
      expect(backOff.activeOn(flagged.add(const Duration(days: 21))), isFalse);
      expect(backOff.restoredDay, flagged.add(const Duration(days: 21)));
    });

    test('days before the flag are untouched', () {
      expect(backOff.scaleOn(flagged.subtract(const Duration(days: 1))), 1);
      expect(backOff.activeOn(flagged.subtract(const Duration(days: 1))), isFalse);
    });
  });
}
