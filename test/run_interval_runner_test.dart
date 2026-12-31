import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/intervals/interval_runner.dart';

void main() {
  IntervalTemplate threeByFive() => IntervalTemplate(
        id: 'tpl-3x5',
        name: '3 x 5',
        blocks: const [
          IntervalBlock(steps: [IntervalStep(kind: IntervalKind.warmup, seconds: 600)]),
          IntervalBlock(repeat: 3, steps: [
            IntervalStep(kind: IntervalKind.work, seconds: 300),
            IntervalStep(kind: IntervalKind.recover, seconds: 60),
          ]),
          IntervalBlock(steps: [IntervalStep(kind: IntervalKind.cooldown, seconds: 300)]),
        ],
      );

  test('the session advances through the plan and finishes', () {
    final runner = IntervalRunner(threeByFive().steps);
    final entered = <int>[];
    var finished = false;

    for (var sec = 0; sec <= 600 + 3 * 360 + 300; sec++) {
      final update = runner.update(movingSec: sec, distanceM: sec * 3.0);
      entered.addAll(update.entered.map((event) => event.index));
      finished = update.finished;
    }

    expect(entered, [1, 2, 3, 4, 5, 6, 7]);
    expect(finished, isTrue);
    expect(runner.current, isNull);
    expect(runner.records, hasLength(8));
    expect(runner.records[1].actualSec, 300);
    expect(runner.records[2].actualSec, 60);
  });

  test('a sparse tick carries its overshoot into the next step', () {
    final runner = IntervalRunner(const [
      IntervalStep(kind: IntervalKind.work, seconds: 60),
      IntervalStep(kind: IntervalKind.recover, seconds: 60),
    ]);

    runner.update(movingSec: 0, distanceM: 0);
    final update = runner.update(movingSec: 90, distanceM: 270);

    expect(update.entered.map((e) => e.index), [1]);
    expect(runner.progress!.remainingSec, 30,
        reason: 'the 30 s past the boundary belong to step 2, not discarded');
  });

  test('a distance overshoot carries into the next step', () {
    final runner = IntervalRunner(const [
      IntervalStep(kind: IntervalKind.work, meters: 400),
      IntervalStep(kind: IntervalKind.recover, meters: 400),
    ]);

    runner.update(movingSec: 0, distanceM: 0);
    runner.update(movingSec: 100, distanceM: 500);

    expect(runner.progress!.remainingM, 300,
        reason: '100 m past the boundary already counts toward step 2');
  });

  test('the last three seconds of a step are announced once each', () {
    final runner = IntervalRunner(const [IntervalStep(kind: IntervalKind.work, seconds: 10)]);
    final said = <int>[];

    for (var sec = 0; sec <= 10; sec++) {
      said.addAll(runner.update(movingSec: sec, distanceM: 0).countdowns);
    }

    expect(said, [3, 2, 1]);
  });

  test('a paused run freezes the interval clock', () {
    final runner = IntervalRunner(const [IntervalStep(kind: IntervalKind.work, seconds: 300)]);
    runner.update(movingSec: 0, distanceM: 0);
    runner.update(movingSec: 30, distanceM: 90);
    final before = runner.progress!;

    for (var i = 0; i < 60; i++) {
      runner.update(movingSec: 30, distanceM: 90);
    }
    final after = runner.progress!;

    expect(after.index, before.index);
    expect(after.remainingSec, before.remainingSec);
  });

  test('a distance step ends on the distance, not the clock', () {
    final runner = IntervalRunner(const [IntervalStep(kind: IntervalKind.work, meters: 400)]);

    runner.update(movingSec: 0, distanceM: 0);
    runner.update(movingSec: 60, distanceM: 399);
    expect(runner.progress!.index, 0);
    final update = runner.update(movingSec: 61, distanceM: 401);

    expect(update.finished, isTrue);
    expect(runner.records.single.actualM, closeTo(401, 0.01));
  });

  test('the snapshot carries planned and actual per step', () {
    final runner = IntervalRunner(const [
      IntervalStep(kind: IntervalKind.warmup, seconds: 60),
      IntervalStep(kind: IntervalKind.work, seconds: 30, zone: 4),
    ]);
    for (var sec = 0; sec <= 90; sec++) {
      runner.update(movingSec: sec, distanceM: 0);
    }

    final snap = runner.snapshot(templateId: 'tpl');
    final steps = snap['steps'] as List;

    expect(snap['templateId'], 'tpl');
    expect(steps, hasLength(2));
    expect((steps[0] as Map)['plannedSec'], 60);
    expect((steps[0] as Map)['actualSec'], 60);
    expect((steps[1] as Map)['zone'], 4);
    expect((steps[1] as Map)['actualSec'], 30);
  });

  test('stopping mid-step keeps what was done and marks the rest unreached', () {
    final runner = IntervalRunner(const [
      IntervalStep(kind: IntervalKind.work, seconds: 60),
      IntervalStep(kind: IntervalKind.recover, seconds: 60),
    ]);
    for (var sec = 0; sec <= 30; sec++) {
      runner.update(movingSec: sec, distanceM: 0);
    }
    runner.seal();

    expect(runner.records[0].reached, isTrue);
    expect(runner.records[0].actualSec, 30);
    expect(runner.records[1].reached, isFalse);
    final steps = runner.snapshot()['steps'] as List;
    expect((steps[0] as Map)['actualSec'], 30);
    expect((steps[1] as Map).containsKey('actualSec'), isFalse);
  });

  test('an empty plan is finished from the start', () {
    final runner = IntervalRunner(const []);

    expect(runner.update(movingSec: 0, distanceM: 0).finished, isTrue);
    expect(runner.progress, isNull);
  });
}
