import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/progression/adaptive.dart';

LiftTarget lift(int reps, double loadKg) => LiftTarget(reps: reps, loadKg: loadKg);

List<WorkingSet> sets(int reps, double loadKg, [int count = 3]) => [
  for (var i = 0; i < count; i++) (reps: reps, loadKg: loadKg),
];

LiftOutcome run(
  LiftTarget target,
  List<WorkingSet> performed, {
  int base = 8,
  double step = 2.5,
  int prior = 0,
  bool assisted = false,
}) => advanceLift(
  target: target,
  baseReps: base,
  workingSets: performed,
  stepKg: step,
  priorMisses: prior,
  assisted: assisted,
);

void main() {
  group('strength', () {
    test('every working set at the target advances one rep', () {
      final out = run(lift(8, 100), sets(8, 100));
      expect(out.target, lift(9, 100));
      expect(out.move, LiftMove.rep);
      expect(out.misses, 0);
    });

    test('a rep below the ceiling still advances one rep', () {
      final out = run(lift(9, 100), sets(10, 100));
      expect(out.target, lift(10, 100));
      expect(out.move, LiftMove.rep);
    });

    test('the ceiling adds a step and returns the reps to the base', () {
      final out = run(lift(10, 100), sets(10, 100));
      expect(out.target, lift(8, 102.5));
      expect(out.move, LiftMove.load);
    });

    test('a set short of the target holds the target', () {
      final out = run(lift(8, 100), [...sets(8, 100, 2), (reps: 7, loadKg: 100.0)]);
      expect(out.target, lift(8, 100));
      expect(out.move, LiftMove.hold);
      expect(out.misses, 1);
    });

    test('a second miss holds and counts', () {
      final out = run(lift(8, 100), sets(7, 100), prior: 1);
      expect(out.target, lift(8, 100));
      expect(out.move, LiftMove.hold);
      expect(out.misses, 2);
    });

    test('a third miss deloads a tenth', () {
      final out = run(lift(8, 100), sets(6, 100), prior: 2);
      expect(out.target, lift(8, 90));
      expect(out.move, LiftMove.deload);
      expect(out.misses, 0);
    });

    test('a deload rounds to the nearest step', () {
      final out = run(lift(8, 101), sets(6, 101), prior: 2);
      expect(out.target.loadKg, 90);
    });

    test('a lighter set does not count as hitting the target', () {
      final out = run(lift(8, 100), sets(8, 95));
      expect(out.move, LiftMove.hold);
      expect(out.misses, 1);
    });

    test('a bodyweight exercise holds at the ceiling', () {
      final out = run(lift(10, 0), sets(10, 0), step: 0);
      expect(out.target, lift(10, 0));
      expect(out.move, LiftMove.hold);
    });

    test('a bodyweight exercise still adds reps below the ceiling', () {
      final out = run(lift(9, 0), sets(9, 0), step: 0);
      expect(out.target, lift(10, 0));
      expect(out.move, LiftMove.rep);
    });

    test('a miss with no load to shed holds', () {
      final out = run(lift(8, 0), sets(7, 0), step: 0, prior: 2);
      expect(out.target, lift(8, 0));
      expect(out.move, LiftMove.hold);
    });

    test('an assisted exercise gives up assistance at the ceiling', () {
      final out = run(lift(10, 30), sets(10, 30), step: 5, assisted: true);
      expect(out.target, lift(8, 25));
      expect(out.move, LiftMove.load);
    });

    test('an assisted deload adds assistance', () {
      final out = run(lift(8, 30), sets(6, 30), step: 5, prior: 2, assisted: true);
      expect(out.target, lift(8, 35));
      expect(out.move, LiftMove.deload);
    });

    test('an empty session changes nothing', () {
      final out = run(lift(8, 100), const [], prior: 1);
      expect(out.target, lift(8, 100));
      expect(out.move, LiftMove.none);
      expect(out.misses, 1);
    });
  });

  group('stall streaks', () {
    JudgedLift judged(int reps, int targetReps, [double load = 100]) =>
        (target: LiftTarget(reps: targetReps, loadKg: load), sets: sets(reps, load));

    test('counts consecutive sessions that missed the target they were given', () {
      expect(missedStreak([judged(7, 8), judged(7, 8), judged(6, 8)]), 3);
    });

    test('a hit ends the streak', () {
      expect(missedStreak([judged(8, 8), judged(6, 8)]), 0);
      expect(missedStreak([judged(6, 8), judged(8, 8)]), 1);
    });

    test('the session that earned an advance is not counted against the new target', () {
      expect(missedStreak([judged(8, 9), judged(8, 8), judged(7, 8)]), 1);
    });

    test('a miss at the previous load is not counted after a deload', () {
      expect(missedStreak([judged(7, 8, 90), judged(6, 8, 100), judged(6, 8, 100)]), 1);
    });
  });

  group('running blocks', () {
    test('week one is the target that was asked', () {
      expect(const RunningBlock(startKm: 30).targetKm, 30);
    });

    test('the building weeks add a tenth of the block start', () {
      expect(const RunningBlock(startKm: 30, week: 2).targetKm, 33);
      expect(const RunningBlock(startKm: 30, week: 3).targetKm, 36);
    });

    test('the down week is seventy percent of the block start', () {
      expect(const RunningBlock(startKm: 30, week: 4).targetKm, 21);
    });

    test('a week at target advances the block', () {
      expect(const RunningBlock(startKm: 30).after(30)?.week, 2);
    });

    test('a short week holds the target', () {
      expect(const RunningBlock(startKm: 30).after(29.4), isNull);
    });

    test('the fourth week starts a new block at the last peak', () {
      final next = const RunningBlock(startKm: 30, week: 4).after(21);
      expect(next, isNotNull);
      expect(next!.week, 1);
      expect(next.startKm, 36);
      expect(next.targetKm, 36);
    });

    test('a target rounds to a tenth of a kilometre', () {
      expect(const RunningBlock(startKm: 21.7, week: 2).targetKm, 23.9);
      expect(const RunningBlock(startKm: 21.7, week: 4).targetKm, 15.2);
    });
  });
}
