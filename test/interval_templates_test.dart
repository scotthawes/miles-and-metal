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
}
