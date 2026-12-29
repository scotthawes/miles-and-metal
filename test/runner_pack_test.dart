import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/runs/intervals/interval_import.dart';
import 'package:gymmane/runs/intervals/interval_model.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final raw = File('docs/plans/running/import-pack/runner-sessions.json').readAsStringSync();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
  });

  test('the pack parses into three routines and four interval templates', () {
    final plans = parsePlan(raw);
    final intervals = parseIntervalTemplates(raw);

    expect(plans, hasLength(3));
    expect(plans.every((plan) => plan.items.isNotEmpty), isTrue);
    expect(plans.map((plan) => plan.name), contains('Runner Strength A · Hinge & Single Leg'));
    expect(intervals, hasLength(4));
    expect(intervals.map((template) => template.name), contains('VO2 intervals 5 x 4 min'));
    expect(intervals.every((template) => template.isValid), isTrue);
    final tempo = intervals.firstWhere((template) => template.id == 'r-tempo20');
    expect(tempo.purpose, RunSessionPurpose.threshold);
    expect(tempo.notes, isNotEmpty);
    expect(tempo.steps.first.target, isNull);
    expect(tempo.steps[1].target, const StepTarget(racePace: RacePace.threshold));
    final easy = intervals.firstWhere((template) => template.id == 'r-easy-strides');
    expect(easy.purpose, RunSessionPurpose.easy);
    expect(easy.steps[1].target, const StepTarget(racePace: RacePace.strides));
  });

  test('the pack applies as three routines in the Runner S&C group', () {
    final result = fit.applyPlan(parsePlan(raw));

    expect(result.routines, 3);
    expect(result.added, greaterThan(0));
    expect(result.missed, isEmpty);
    expect(fit.routines.where((routine) => routine.group == 'Runner S&C'), hasLength(3));
  });

  test('every exercise in the pack exists in the catalogue', () {
    for (final plan in parsePlan(raw)) {
      for (final item in plan.items) {
        expect(fit.matchExerciseByName(item.name), isNotNull, reason: item.name);
      }
    }
  });

  test('a JSON without intervals parses to none', () {
    expect(parseIntervalTemplates('{"routines": []}'), isEmpty);
    expect(parseIntervalTemplates('not json'), isEmpty);
  });

  test('malformed interval entries are skipped, not fatal', () {
    expect(parseIntervalTemplates('{"intervals":"nope"}'), isEmpty);
    expect(parseIntervalTemplates('{"intervals":[{"blocks":[]}]}'), isEmpty);
    final generated = parseIntervalTemplates(
      '{"intervalTemplates":[{"name":"Imported","blocks":[{"repeat":1,"steps":[{"kind":"work","sec":60}]}]}]}',
    );
    expect(generated.single.isValid, isTrue);
    expect(generated.single.id, startsWith('import-'));
  });
}
