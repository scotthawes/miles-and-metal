import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/progress_shot.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('tolerant parsing', () {
    test('drifted fields default instead of throwing', () {
      final e = ProgressEntry.fromJson({'id': 42, 'd': '2026-01-01T08:00:00.000', 'w': '80.5', 'n': 7});
      expect(e.id, '42');
      expect(e.weightKg, 80.5);
      expect(e.note, '7');
    });

    test('a non-map shots field is treated as no shots', () {
      final e = ProgressEntry.fromJson({'id': 'p1', 's': 'front'});
      expect(e.shots, isEmpty);
      expect(e.isEmpty, isTrue);
    });

    test('an unparseable date falls back instead of throwing', () {
      expect(ProgressEntry.fromJson({'id': 'p1', 'd': 123}).date, isNotNull);
    });
  });

  group('store load salvage', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      fit.resetAllData();
    });

    test('one malformed shot entry does not abort the whole load', () async {
      fit.shots.add(ProgressEntry(id: 'good', date: DateTime(2026, 1, 1), shots: const {'front': 'a.jpg'}));
      fit.persistNow();
      final data = Store.instance.load();
      (data['shots'] as List).add({'id': 'bad', 's': 'front'});
      (data['shots'] as List).add('junk');
      Store.instance.save(data);

      fit.loadFromStore();

      expect(fit.shots.map((e) => e.id), contains('good'));
    });
  });
}
