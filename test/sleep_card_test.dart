import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/services/health_metrics.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/sleep_card.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: const MediaQueryData(alwaysUse24HourFormat: true),
            child: const Scaffold(body: SleepCard()),
          ),
        ),
      );

  testWidgets('without permission or data the card is absent', (tester) async {
    await pump(tester);

    expect(find.text(t.healthSleep), findsNothing);
  });

  testWidgets('last night shows its duration and its bedtime and wake time', (tester) async {
    final now = DateTime.now();
    final wake = DateTime(now.year, now.month, now.day, 6, 50);
    fit.healthShown.add(HealthMetric.sleep);
    fit.healthByDay[HealthMetric.sleep] = {
      HealthMetrics.dayKey(wake): [450, wake.millisecondsSinceEpoch.toDouble()],
    };

    expect(fit.sleepAvailable, isTrue);
    await pump(tester);

    expect(find.byType(SoftCard), findsOneWidget, reason: 'the card builds');
    expect(find.text(t.healthSleep), findsOneWidget);
    expect(find.text('7:30'), findsOneWidget);
    expect(find.text('23:20 – 06:50'), findsOneWidget);
  });

  testWidgets('an old night is not shown as last night', (tester) async {
    final now = DateTime.now();
    final old = DateTime(now.year, now.month, now.day - 3, 6, 50);
    fit.healthShown.add(HealthMetric.sleep);
    fit.healthByDay[HealthMetric.sleep] = {
      HealthMetrics.dayKey(old): [450, old.millisecondsSinceEpoch.toDouble()],
    };

    await pump(tester);

    expect(find.text(t.healthSleep), findsNothing);
  });
}
