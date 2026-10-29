import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import 'app_ui.dart';

class AppearancePicker extends StatelessWidget {
  const AppearancePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    return AppGlassCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          for (final option in AppAppearance.values)
            RadioListTile<AppAppearance>(
              value: option,
              groupValue: controller.appearance,
              onChanged: (value) {
                if (value != null) controller.select(value);
              },
              activeColor: AppPalette.of(context).accent,
              title: Text(switch (option) {
                AppAppearance.light => 'Light',
                AppAppearance.dark => 'Dark',
                AppAppearance.teal => 'Teal',
              }),
              secondary: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: switch (option) {
                    AppAppearance.light => AppPalette.light.background,
                    AppAppearance.dark => AppPalette.dark.background,
                    AppAppearance.teal => AppPalette.teal.background,
                  },
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppPalette.of(context).border),
                ),
                child: Icon(
                  switch (option) {
                    AppAppearance.light => Icons.light_mode_outlined,
                    AppAppearance.dark => Icons.dark_mode_outlined,
                    AppAppearance.teal => Icons.water_drop_outlined,
                  },
                  size: 18,
                  color:
                      option == AppAppearance.light
                          ? AppPalette.light.ink
                          : AppPalette.dark.ink,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            ),
        ],
      ),
    );
  }
}
