import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  IntervalTemplate template() => IntervalTemplate(
        id: 'tpl-1',
        name: '  3 x 5  ',
        blocks: const [
          IntervalBlock(steps: [IntervalStep(kind: IntervalKind.warmup, seconds: 300)]),
          IntervalBlock(repeat: 3, steps: [
            IntervalStep(kind: IntervalKind.work, seconds: 300, zone: 4),
            IntervalStep(kind: IntervalKind.recover, seconds: 60),
          ]),
        ],
      );

  test('duplicate ids in saved data load once, first wins', () {
    fit.saveIntervalTemplate(template());
    fit.persistNow();
    final data = Store.instance.load();
    final list = data['intervalTemplates'] as List;
    list.add(list.first);
    Store.instance.save(data);

    fit.loadFromStore();

    expect(fit.intervalTemplates.where((t) => t.id == 'tpl-1'), hasLength(1));
  });

  test('a template is saved, trimmed and comes back after a reload', () {
    fit.saveIntervalTemplate(template());
    fit.persistNow();
    fit.loadFromStore();

    final back = fit.intervalTemplateById('tpl-1')!;
    expect(back.name, '3 x 5');
    expect(back.steps, hasLength(7));
    expect(back.steps[1].zone, 4);
  });

  test('saving the same id replaces the template', () {
    fit.saveIntervalTemplate(template());
    fit.saveIntervalTemplate(template().copyWith(name: 'Renamed'));

    expect(fit.intervalTemplates, hasLength(1));
    expect(fit.intervalTemplateById('tpl-1')!.name, 'Renamed');
  });

  test('deleting removes the template and the blob', () {
    fit.saveIntervalTemplate(template());
    fit.deleteIntervalTemplate('tpl-1');

    expect(fit.intervalTemplates, isEmpty);
    expect(fit.toJson().containsKey('intervalTemplates'), isFalse);
  });

  test('reset clears the templates', () {
    fit.saveIntervalTemplate(template());
    fit.resetAllData();

    expect(fit.intervalTemplates, isEmpty);
  });

  test('a restore carries the templates', () {
    fit.saveIntervalTemplate(template());
    final backup = fit.toJson();
    fit.resetAllData();
    expect(fit.intervalTemplates, isEmpty);

    fit.applyBackup(backup);

    expect(fit.intervalTemplateById('tpl-1'), isNotNull);
    expect(fit.intervalTemplates.single.steps, hasLength(7));
  });

  test('the settings blob carries the templates, so a backup does', () {
    fit.saveIntervalTemplate(template());

    expect((fit.toJson()['intervalTemplates'] as List).single['id'], 'tpl-1');
  });

  test('purpose, notes, provenance and step targets round-trip through a reload and backup', () {
    final rich = IntervalTemplate(
      id: 'rich',
      name: 'Cruise 4 x 6',
      purpose: RunSessionPurpose.threshold,
      notes: 'Stay controlled on the first rep',
      source: 'GymMane runner pack',
      licence: 'Original structure',
      blocks: const [
        IntervalBlock(repeat: 1, steps: [
          IntervalStep(kind: IntervalKind.warmup, seconds: 600, target: StepTarget(racePace: RacePace.easy)),
        ]),
        IntervalBlock(repeat: 4, steps: [
          IntervalStep(
            kind: IntervalKind.work,
            meters: 1000,
            zone: 4,
            target: StepTarget(racePace: RacePace.threshold, effort: 'comfortably hard'),
          ),
          IntervalStep(kind: IntervalKind.recover, seconds: 60, target: StepTarget(paceLowSec: 360, paceHighSec: 390)),
        ]),
      ],
    );
    fit.saveIntervalTemplate(rich);
    fit.persistNow();
    fit.loadFromStore();

    final back = fit.intervalTemplateById('rich')!;
    expect(back.purpose, RunSessionPurpose.threshold);
    expect(back.notes, 'Stay controlled on the first rep');
    expect(back.source, 'GymMane runner pack');
    expect(back.licence, 'Original structure');
    expect(back.steps[1].target, const StepTarget(racePace: RacePace.threshold, effort: 'comfortably hard'));
    expect(back.steps[2].target, const StepTarget(paceLowSec: 360, paceHighSec: 390));

    final backup = fit.toJson();
    fit.resetAllData();
    fit.applyBackup(backup);
    final restored = fit.intervalTemplateById('rich')!;
    expect(restored.purpose, RunSessionPurpose.threshold);
    expect(restored.steps[2].target, const StepTarget(paceLowSec: 360, paceHighSec: 390));
  });

  test('a legacy template without purpose, notes or targets stays valid with no target', () {
    final legacy = IntervalTemplate.fromJson({
      'id': 'legacy',
      'name': 'Legacy 4 x 4',
      'blocks': [
        {'repeat': 4, 'steps': [{'kind': 'work', 'sec': 240, 'zone': 5}, {'kind': 'recover', 'sec': 60}]},
      ],
    });
    expect(legacy.isValid, isTrue);
    expect(legacy.purpose, isNull);
    expect(legacy.notes, '');
    expect(legacy.source, isNull);
    expect(legacy.licence, isNull);
    expect(legacy.steps.first.target, isNull);
    expect(legacy.toJson().containsKey('target'), isFalse);
  });
}
