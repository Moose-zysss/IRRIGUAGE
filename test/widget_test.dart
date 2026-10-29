import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/screens/splash_screen.dart';

void main() {
  // The old test pumped the whole MyApp. That needs Firebase (HistoryProvider
  // -> FirebaseFirestore.instance, SplashScreen -> FirebaseAuth) and looked
  // for text / widgets the splash screen doesn't have, so it could not pass.
  // This one tests the splash screen on its own.
  testWidgets('Splash screen shows branding and a progress bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Irrigauge'), findsOneWidget);
    expect(find.text('Smart Irrigation System'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Unmount before the 2.5 s animation ends, so the navigation step that
    // needs Firebase never runs.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
