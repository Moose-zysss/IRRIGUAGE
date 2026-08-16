import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:irriguage/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Set up mock SharedPreferences before each test
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App starts and shows splash screen', (
    WidgetTester tester,
  ) async {
    // Create a mock SharedPreferences instance
    final prefs = await SharedPreferences.getInstance();

    // Build the app with the required prefs parameter
    await tester.pumpWidget(MyApp(prefs: prefs));

    // Verify that the splash screen is displayed
    expect(find.text('Irriguage'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
