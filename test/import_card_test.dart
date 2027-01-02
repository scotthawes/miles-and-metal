import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/import_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setAppLanguage('en');
    fit.onboarded = true;
    fit.session = null;
    fit.route = 'preferences/data';
  });

  tearDown(() {
    fit.route = 'home';
    setAppLanguage('en');
  });

  testWidgets('the import card and sheet name GPX and TCX', (tester) async {
    tester.view.physicalSize = const Size(960, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const GymManeApp());
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    expect(kImportApps, contains('GPX/TCX'));
    expect(t.importCardBody, contains('GPX'));
    expect(t.importCardBody, contains('TCX'));
    expect(find.byType(ImportCard), findsOneWidget);
    expect(find.text(t.importCardBody), findsOneWidget);
    expect(find.textContaining('GPX'), findsWidgets);
    expect(find.textContaining('TCX'), findsWidgets);

    await tester.tap(find.byType(ImportCard));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text(t.importFromApp), findsOneWidget);
    expect(find.text(t.importApps), findsOneWidget);
    expect(t.importApps, contains('files'));
    expect(find.text('GPX/TCX'), findsWidgets);
    expect(find.text(t.importGpxTcx), findsOneWidget);
    expect(t.importGpxTcx, contains('.gpx'));
    expect(t.importGpxTcx, contains('.tcx'));
    expect(find.text(t.importAppsHint), findsOneWidget);
    expect(find.text(t.importHint), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
