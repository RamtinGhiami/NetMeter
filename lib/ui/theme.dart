import 'package:flutter/material.dart';

import 'i18n.dart';

/// Colours and shapes of the app: a dark Material 3 look with soft rounded cards, a left rail and one blue accent.
class Palette {
  /// Set from the resolved brightness before every build, see [applyBrightness].
  static bool light = false;
  static void applyBrightness(Brightness b) => light = b == Brightness.light;

  static Color get background => light ? const Color(0xFFF3F4F7) : const Color(0xFF101113);
  static Color get rail => light ? const Color(0xFFE8EAEF) : const Color(0xFF141517);
  static Color get card => light ? const Color(0xFFFFFFFF) : const Color(0xFF1D1F22);
  static Color get cardHigh => light ? const Color(0xFFE6E8EE) : const Color(0xFF26292D);
  static Color get outline => light ? const Color(0xFFD3D6DD) : const Color(0xFF2E3136);
  static Color get text => light ? const Color(0xFF1B1D21) : const Color(0xFFEDEEF0);
  static Color get muted => light ? const Color(0xFF5F6670) : const Color(0xFF9BA0A8);
  static Color get accent => light ? const Color(0xFF1E6FE8) : const Color(0xFF3B8BFF);
  static Color get ok => light ? const Color(0xFF1E9E45) : const Color(0xFF34C759);
  static Color get warn => light ? const Color(0xFFD98200) : const Color(0xFFFFB020);
  static Color get danger => light ? const Color(0xFFD93A3A) : const Color(0xFFFF5C5C);
}

/// The chosen appearance; the app rebuilds when it changes.
final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.system);

/// Set by the app shell: takes a picture of the current screen, applies the change and fades the picture out.
Future<void> Function(VoidCallback change)? themeChangeHook;

Future<void> animatedThemeChange(VoidCallback change) async {
  final hook = themeChangeHook;
  if (hook == null) {
    change();
  } else {
    await hook(change);
  }
}

/// Bumped when the system brightness changes.
final themeTick = ValueNotifier<int>(0);

ThemeMode themeModeFrom(String s) => switch (s) { 'light' => ThemeMode.light, 'dark' => ThemeMode.dark, _ => ThemeMode.system };

ThemeData buildTheme(Brightness brightness) {
  Palette.applyBrightness(brightness);
  final scheme = ColorScheme.fromSeed(seedColor: Palette.accent, brightness: brightness).copyWith(
    surface: Palette.background,
    primary: Palette.accent,
    onSurface: Palette.text,
    surfaceContainerHighest: Palette.cardHigh,
    outline: Palette.outline,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.background,
    fontFamily: isFa ? 'YekanBakh' : 'Segoe UI',
    textTheme: TextTheme(
      headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: Palette.text),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Palette.text),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.text),
      bodyMedium: TextStyle(fontSize: 14, color: Palette.text),
      bodySmall: TextStyle(fontSize: 12.5, color: Palette.muted),
    ),
    dividerColor: Palette.outline,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Palette.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Palette.accent : Palette.cardHigh),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.cardHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Palette.accent, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.accent,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.text,
        side: BorderSide(color: Palette.outline),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    sliderTheme: SliderThemeData(activeTrackColor: Palette.accent, thumbColor: Palette.accent, inactiveTrackColor: Palette.cardHigh),
  );
}
