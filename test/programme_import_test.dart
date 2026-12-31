import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/runs/intervals/interval_import.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/runs/programmes/programme_import.dart';
import 'package:gymmane/screens/plan_import_sheet.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pack = File('docs/plans/running/import-pack/runner-sessions.json').readAsStringSync();
  final starter =
      File('docs/plans/running/import-pack/starter-programme.json').readAsStringSync();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
    setAppLanguage('en');
  });

  test('two programmes with the same name and no ids do not overwrite each other', () {
    Map<String, Object?> programme() => {
          'name': '5K Beginner',
          'weeks': [
            {
              'phase': 'Base',
              'days': {
                'mon': [
                  {'routine': 'Known Lift'},
                ],
              },
            },
          ],
        };
    final parsed = parseProgrammes(jsonEncode({
      'programmes': [programme(), programme()],
    }));
    final ids = [for (final p in parsed) p.id];
    expect(parsed, hasLength(2));
    expect(ids.toSet(), hasLength(2), reason: 'generated ids must be unique: $ids');
  });

  void applyStarter() {
    fit.applyPlan(parsePlan(starter));
    for (final template in parseIntervalTemplates(starter)) {
      fit.saveIntervalTemplate(template);
    }
    return;
  }

  test('the existing runner pack has routines and intervals but no programmes', () {
    expect(parseProgrammes(pack), isEmpty);
    expect(parsePlan(pack), hasLength(3));
    expect(parseIntervalTemplates(pack), hasLength(4));
  });

  test('the starter fixture imports its routines, run sessions and 4-week programme with provenance', () {
    applyStarter();
    final parsed = parseProgrammes(starter);
    expect(parsed, hasLength(1));
    final result = fit.applyProgrammes(parsed);

    expect(result.added, 1);
    expect(result.updated, 0);
    expect(result.missing, isEmpty);
    expect(fit.programmes, hasLength(1));
    final programme = fit.programmes.single;
    expect(programme.name, 'Starter Running + Strength · 4 weeks');
    expect(programme.source, contains('training-research.md'));
    expect(programme.licence, 'GPL-3.0-or-later');
    expect(programme.weeks, hasLength(4));
    expect(programme.weeks.map((w) => w.phase), ['Base', 'Base', 'Build', 'Recovery']);

    final monday = programme.weeks.first.slotsOn(1).single;
    expect(monday.isStrength, isTrue);
    expect(fit.routineById(monday.routineId!), isNotNull);
    expect(fit.routineById(monday.routineId!)!.name, 'Starter Strength A · Hinge & Single Leg');

    final tuesday = programme.weeks.first.slotsOn(2).single;
    expect(tuesday.isRun, isTrue);
    expect(fit.intervalTemplateById(tuesday.runSessionId!)!.name, 'Easy + strides');
    expect(fit.intervalTemplateById(tuesday.runSessionId!)!.purpose, RunSessionPurpose.easy);
    expect(fit.intervalTemplateById('gm-tempo')!.purpose, RunSessionPurpose.threshold);
    expect(fit.intervalTemplateById('gm-long')!.purpose, RunSessionPurpose.longRun);

    for (final week in programme.weeks) {
      for (final slots in week.days.values) {
        for (final slot in slots) {
          expect(fit.isProgrammeSlotMissing(slot), isFalse, reason: '${slot.toJson()}');
        }
      }
    }
  });

  test('re-importing the starter fixture updates without duplicating routines or programmes', () {
    applyStarter();
    fit.applyProgrammes(parseProgrammes(starter));
    final routineCount = fit.routines.length;
    final templateCount = fit.intervalTemplates.length;

    final plans = fit.applyPlan(parsePlan(starter));
    for (final template in parseIntervalTemplates(starter)) {
      fit.saveIntervalTemplate(template);
    }
    final result = fit.applyProgrammes(parseProgrammes(starter));

    expect(plans.routines, 0);
    expect(fit.routines.length, routineCount);
    expect(fit.intervalTemplates.length, templateCount);
    expect(result.added, 0);
    expect(result.updated, 1);
    expect(fit.programmes, hasLength(1));
  });

  test('a pack with missing programme references reports them without failing', () {
    final raw = jsonEncode({
      'routines': [
        {
          'name': 'Known Lift',
          'exercises': [
            {'name': 'Barbell Bench Press', 'sets': 3, 'reps': 8},
          ],
        },
      ],
      'intervalTemplates': [
        {
          'id': 'known-run',
          'name': 'Known run',
          'purpose': 'easy',
          'blocks': [
            {
              'repeat': 1,
              'steps': [
                {'kind': 'work', 'sec': 600},
              ],
            },
          ],
        },
      ],
      'programmes': [
        {
          'id': 'p-partial',
          'name': 'Partial pack',
          'weeks': [
            {
              'phase': 'Base',
              'days': {
                'mon': [
                  {'routine': 'Known Lift'},
                  {'routine': 'Missing Lift'},
                ],
                'tue': [
                  {'runSessionId': 'known-run'},
                  {'runSessionId': 'missing-run'},
                ],
              },
            },
          ],
        },
      ],
    });
    fit.applyPlan(parsePlan(raw));
    for (final template in parseIntervalTemplates(raw)) {
      fit.saveIntervalTemplate(template);
    }
    final result = fit.applyProgrammes(parseProgrammes(raw));

    expect(result.added, 1);
    expect(result.missing, containsAll(['Missing Lift', 'missing-run']));
    final programme = fit.programmeById('p-partial')!;
    final slots = programme.weeks.single.slotsOn(1);
    expect(slots, hasLength(2));
    expect(fit.isProgrammeSlotMissing(slots[0]), isFalse);
    expect(fit.isProgrammeSlotMissing(slots[1]), isTrue);
    expect(fit.isProgrammeSlotMissing(programme.weeks.single.slotsOn(2)[0]), isFalse);
    expect(fit.isProgrammeSlotMissing(programme.weeks.single.slotsOn(2)[1]), isTrue);
  });

  test('an exported programme pack round-trips through reset and import', () async {
    applyStarter();
    fit.applyProgrammes(parseProgrammes(starter));
    fit.setActiveProgramme(fit.programmes.single.id);

    final json = fit.exportProgrammePack();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['programmes'], hasLength(1));
    expect(decoded['intervalTemplates'], hasLength(3));
    expect((decoded['programmes'] as List).single['source'], contains('training-research.md'));

    final plainRoutine = fit.exportPlanJson([fit.routines.first]);
    expect(jsonDecode(plainRoutine).containsKey('programmes'), isFalse,
        reason: 'existing routine exports keep their old shape');

    await fit.resetAllData();
    expect(fit.programmes, isEmpty);

    fit.applyPlan(parsePlan(json));
    for (final template in parseIntervalTemplates(json)) {
      fit.saveIntervalTemplate(template);
    }
    final result = fit.applyProgrammes(parseProgrammes(json));

    expect(result.added, 1);
    expect(result.missing, isEmpty);
    final restored = fit.programmes.single;
    expect(restored.name, 'Starter Running + Strength · 4 weeks');
    expect(restored.weeks, hasLength(4));
    expect(restored.weeks.first.days[1]!.single.routineId, isNotNull);
    expect(fit.intervalTemplateById('gm-tempo')!.purpose, RunSessionPurpose.threshold);
  });

  testWidgets('the import sheet previews a programme with weeks and missing references, then applies', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final raw = jsonEncode({
      'programmes': [
        {
          'id': 'p-preview',
          'name': 'Preview programme',
          'source': 'Unit fixture',
          'weeks': [
            {
              'phase': 'Base',
              'days': {
                'mon': [
                  {'routine': 'Missing Lift'},
                ],
              },
            },
            {
              'phase': 'Build',
              'days': {
                'tue': [
                  {'runSessionId': 'missing-run'},
                ],
              },
            },
          ],
        },
      ],
    });

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showPlanImportSheet(context, text: raw),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.text('Preview programme'), findsOneWidget);
    expect(find.textContaining(t.programmeWeekCount(2)), findsOneWidget);
    expect(find.textContaining('Base → Build'), findsOneWidget);
    expect(find.text(t.aiMissing(2)), findsOneWidget);
    expect(find.textContaining('Missing Lift'), findsOneWidget);

    await tester.ensureVisible(find.text(t.importAction));
    await tester.pump();
    await tester.tap(find.text(t.importAction));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(fit.programmes, hasLength(1));
    expect(fit.programmes.single.name, 'Preview programme');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
