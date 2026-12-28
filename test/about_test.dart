import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/about_screen.dart';
import 'package:gymmane/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('About shows the upstream attribution, fork notice and licence link', (tester) async {
    setAppLanguage('en');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: AboutScreen()),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.byKey(const ValueKey('about-legal')), findsOneWidget);
    expect(find.byKey(const ValueKey('about-fork-attribution')), findsOneWidget);
    expect(find.text('Based on GymMane by InlitX'), findsOneWidget);
    expect(find.text(t.forkNotice), findsOneWidget);
    expect(find.byKey(const ValueKey('about-license-link')), findsOneWidget);
    expect(find.text(t.licenceTerms), findsOneWidget);
    expect(find.text('scotthawes/miles-and-metal'), findsOneWidget);
    expect(find.text('Miles & Metal'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
