import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
  });

  test('the two heart-rate numbers survive a reload', () {
    fit.maxHr = 192;
    fit.restingHr = 48;
    fit.persistNow();

    fit.maxHr = null;
    fit.restingHr = null;
    fit.loadFromStore();

    expect(fit.maxHr, 192);
    expect(fit.restingHr, 48);
  });

  test('zones fall back to age-based max and a resting default', () {
    fit.maxHr = null;
    fit.restingHr = null;
    fit.profile.age = 30;

    expect(fit.zoneModel.maxHr, 190);
    expect(fit.zoneModel.restingHr, 60);
  });

  test('a set max heart rate wins over the age default', () {
    fit.profile.age = 30;
    fit.maxHr = 200;
    fit.restingHr = 50;

    expect(fit.zoneModel.bounds, [125, 140, 155, 170, 185]);
  });

  test('resetting the app clears both numbers', () {
    fit.maxHr = 192;
    fit.restingHr = 48;

    fit.resetAllData();

    expect(fit.maxHr, isNull);
    expect(fit.restingHr, isNull);
  });
}
