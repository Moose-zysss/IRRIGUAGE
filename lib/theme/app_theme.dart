import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppAppearance { light, dark, teal }

class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs) {
    final saved = _prefs.getString('appearance');
    _appearance = AppAppearance.values.firstWhere(
      (value) => value.name == saved,
      orElse: () => AppAppearance.teal,
    );
  }

  final SharedPreferences _prefs;
  late AppAppearance _appearance;
  AppAppearance get appearance => _appearance;

  Future<void> select(AppAppearance value) async {
    if (value == _appearance) return;
    _appearance = value;
    notifyListeners();
    await _prefs.setString('appearance', value.name);
  }
}

/// Semantic colors for custom-painted surfaces as well as Material controls.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.border,
    required this.accent,
    required this.onAccent,
  });

  final Color background, surface, ink, muted, border, accent, onAccent;
  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? teal;

  static const light = AppPalette(
    background: Color(0xFFF5F7F7),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF172526),
    muted: Color(0xFF556568),
    border: Color(0xFFDCE4E4),
    accent: Color(0xFF176E70),
    onAccent: Color(0xFFFFFFFF),
  );
  static const dark = AppPalette(
    background: Color(0xFF111617),
    surface: Color(0xFF1B2224),
    ink: Color(0xFFEDF2F2),
    muted: Color(0xFFA6B5B7),
    border: Color(0xFF334043),
    accent: Color(0xFF80CBC4),
    onAccent: Color(0xFF102C2C),
  );
  static const teal = AppPalette(
    background: Color(0xFF0B3B3F),
    surface: Color(0xFF164A4E),
    ink: Color(0xFFF0F8F7),
    muted: Color(0xFFB1CECE),
    border: Color(0xFF326266),
    accent: Color(0xFF83D5CD),
    onAccent: Color(0xFF0B3B3F),
  );

  bool get _light => ink.computeLuminance() < 0.4;
  Color get success =>
      _light ? const Color(0xFF257346) : const Color(0xFF8AD4A4);
  Color get warning =>
      _light ? const Color(0xFF8B570E) : const Color(0xFFF1B45E);
  Color get info => _light ? const Color(0xFF176B99) : const Color(0xFF83C8EE);
  Color get danger =>
      _light ? const Color(0xFFB33131) : const Color(0xFFFFA3A3);

  BoxDecoration get panel => BoxDecoration(
    color: surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: border),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? border,
    Color? accent,
    Color? onAccent,
  }) => AppPalette(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    border: border ?? this.border,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

class AppTheme {
  static ThemeData forAppearance(AppAppearance appearance) {
    final colors = switch (appearance) {
      AppAppearance.light => AppPalette.light,
      AppAppearance.dark => AppPalette.dark,
      AppAppearance.teal => AppPalette.teal,
    };
    final brightness =
        appearance == AppAppearance.light ? Brightness.light : Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: brightness,
    ).copyWith(
      primary: colors.accent,
      onPrimary: colors.onAccent,
      surface: colors.surface,
      onSurface: colors.ink,
      onSurfaceVariant: colors.muted,
      outline: colors.border,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [colors],
      scaffoldBackgroundColor: colors.background,
      dividerColor: colors.border,
      textTheme: ThemeData(
        brightness: brightness,
      ).textTheme.apply(bodyColor: colors.ink, displayColor: colors.ink),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle:
            brightness == Brightness.light
                ? SystemUiOverlayStyle.dark
                : SystemUiOverlayStyle.light,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        labelStyle: TextStyle(color: colors.muted),
        hintStyle: TextStyle(color: colors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.accent.withValues(alpha: 0.14),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.ink,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
