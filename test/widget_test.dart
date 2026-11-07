import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/screens/splash_screen.dart';

void main() {
  testWidgets('Splash screen shows branding and a progress bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Irrigauge'), findsOneWidget);
    expect(find.text('Smart Irrigation System'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    // Unmount before the splash timer starts navigation, which requires
    // Firebase.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
