import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';

void main() {
  IntervalTemplate threeByFive() => IntervalTemplate(
        id: 'tpl-3x5',
        name: '3 x 5',
        blocks: const [
          IntervalBlock(steps: [IntervalStep(kind: IntervalKind.warmup, seconds: 600)]),
          IntervalBlock(repeat: 3, steps: [
            IntervalStep(kind: IntervalKind.work, seconds: 300, zone: 4),
            IntervalStep(kind: IntervalKind.recover, seconds: 60),
          ]),
          IntervalBlock(steps: [IntervalStep(kind: IntervalKind.cooldown, seconds: 300)]),
        ],
      );

  test('a repeat block expands to its rounds in order', () {
    final steps = threeByFive().steps;

    expect(steps, hasLength(8));
    expect(steps.map((step) => step.kind), [
      IntervalKind.warmup,
      IntervalKind.work,
      IntervalKind.recover,
      IntervalKind.work,
      IntervalKind.recover,
      IntervalKind.work,
      IntervalKind.recover,
      IntervalKind.cooldown,
    ]);
    expect(threeByFive().plannedSec, 600 + 3 * (300 + 60) + 300);
  });

  test('a template survives its JSON', () {
    final back = IntervalTemplate.fromJson(threeByFive().toJson());

    expect(back.id, 'tpl-3x5');
    expect(back.name, '3 x 5');
    expect(back.steps, hasLength(8));
    expect(back.steps[1].zone, 4);
  });

  test('an empty name or no steps is not a usable template', () {
    expect(const IntervalTemplate(id: 'a', name: '', blocks: [
      IntervalBlock(steps: [IntervalStep(kind: IntervalKind.work, seconds: 60)]),
    ]).isValid, isFalse);
    expect(const IntervalTemplate(id: 'a', name: 'Run', blocks: []).isValid, isFalse);
    expect(threeByFive().isValid, isTrue);
  });

  test('a step is a duration or a distance, never neither', () {
    expect(const IntervalStep(kind: IntervalKind.work, seconds: 60).byDistance, isFalse);
    expect(const IntervalStep(kind: IntervalKind.work, meters: 400).byDistance, isTrue);
  });
}
