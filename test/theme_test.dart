import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:irriguage/theme/app_theme.dart';
import 'package:irriguage/widgets/appearance_picker.dart';
import 'package:irriguage/widgets/app_ui.dart';
import 'package:irriguage/widgets/ambient_card.dart';
import 'package:irriguage/widgets/custom_text_field.dart';
import 'package:irriguage/widgets/sensor_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (const bool.fromEnvironment('THEME_PREVIEWS')) {
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      for (final entry
          in {
            'Roboto': 'roboto-regular.ttf',
            'MaterialIcons': 'materialicons-regular.otf',
          }.entries) {
        final loader = FontLoader(entry.key);
        loader.addFont(
          File(
            '${artifacts.path}/material_fonts/${entry.value}',
          ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
        await loader.load();
      }
    }
  });

  test('appearance defaults to teal and survives a new controller', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = ThemeController(prefs);
    expect(controller.appearance, AppAppearance.teal);
    for (final appearance in AppAppearance.values) {
      await controller.select(appearance);
      expect(ThemeController(prefs).appearance, appearance);
    }
    await prefs.setString('appearance', 'unknown');
    expect(ThemeController(prefs).appearance, AppAppearance.teal);
    controller.dispose();
  });

  test('text and primary controls meet normal-text contrast', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
    }

    for (final colors in [AppPalette.light, AppPalette.dark, AppPalette.teal]) {
      expect(contrast(colors.ink, colors.surface), greaterThanOrEqualTo(4.5));
      expect(contrast(colors.muted, colors.surface), greaterThanOrEqualTo(4.5));
      expect(
        contrast(colors.muted, colors.background),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(colors.onAccent, colors.accent),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('appearance selector applies and saves every choice', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = ThemeController(prefs);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: Consumer<ThemeController>(
          builder:
              (context, state, _) => MaterialApp(
                theme: AppTheme.forAppearance(state.appearance),
                home: const Scaffold(body: SafeArea(child: AppearancePicker())),
              ),
        ),
      ),
    );
    for (final entry
        in {
          'Light': AppAppearance.light,
          'Dark': AppAppearance.dark,
          'Teal': AppAppearance.teal,
        }.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(controller.appearance, entry.value);
      expect(prefs.getString('appearance'), entry.value.name);
      final context = tester.element(find.byType(AppearancePicker));
      expect(
        Theme.of(context).brightness,
        entry.value == AppAppearance.light ? Brightness.light : Brightness.dark,
      );
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  for (final appearance in AppAppearance.values) {
    testWidgets(
      '${appearance.name} mobile surfaces and dialogs remain usable',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({'appearance': appearance.name});
        final controller = ThemeController(
          await SharedPreferences.getInstance(),
        );
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: controller,
            child: MaterialApp(
              theme: AppTheme.forAppearance(appearance),
              home: RepaintBoundary(
                key: boundaryKey,
                child: Scaffold(
                  appBar: AppBar(title: const Text('Appearance')),
                  body: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const AppearancePicker(),
                      const SizedBox(height: 20),
                      const AmbientCard(
                        humidity: 48,
                        humidityValid: true,
                        temperature: 26.4,
                        temperatureValid: true,
                      ),
                      const SizedBox(height: 16),
                      const Row(
                        children: [
                          Expanded(
                            child: SensorCard(
                              title: 'Soil moisture',
                              moisture: 54,
                              icon: Icons.water_drop_outlined,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: SensorCard(
                              title: 'Soil moisture',
                              moisture: 0,
                              unavailable: true,
                              icon: Icons.water_drop_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const CustomTextField(
                        hint: 'Device name',
                        icon: Icons.sensors,
                      ),
                      Builder(
                        builder:
                            (context) => TextButton(
                              onPressed:
                                  () => AppDialog.info(
                                    context,
                                    title: 'Device details',
                                    message: 'Your settings have been saved.',
                                  ),
                              child: const Text('Open details'),
                            ),
                      ),
                    ],
                  ),
                  bottomNavigationBar: NavigationBar(
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.space_dashboard_outlined),
                        label: 'Dashboard',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.tune),
                        label: 'Threshold',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.history),
                        label: 'History',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        label: 'Settings',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (const bool.fromEnvironment('THEME_PREVIEWS')) {
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final dir = Directory('.dart_tool/theme_previews');
            await dir.create(recursive: true);
            await File(
              '${dir.path}/${appearance.name}.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.ensureVisible(find.text('Open details'));
        await tester.tap(find.text('Open details'));
        await tester.pumpAndSettle();
        expect(find.text('Your settings have been saved.'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(320, 740);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
      },
    );
  }
}
