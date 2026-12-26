import 'package:flutter/material.dart';

class Palette {
  const Palette(this.name, this.primary, this.accent);
  final String name;
  final Color primary;
  final Color accent;
}

const List<Palette> palettes = [
  Palette('أزرق وبرتقالي', Color(0xFF1769AA), Color(0xFFF57C00)),
  Palette('كحلي وذهبي', Color(0xFF0F2742), Color(0xFFD4A12A)),
  Palette('كحلي وسماوي', Color(0xFF1E3A5F), Color(0xFF4FC3F7)),
];

int paletteIndex = 0;
bool darkMode = false;

/// يزيد عند كل تغيير في المظهر ليعاد بناء التطبيق.
final ValueNotifier<int> themeChanges = ValueNotifier(0);

Color get amColor {
  final primary = palettes[paletteIndex].primary;
  return darkMode ? Color.lerp(primary, Colors.white, 0.55)! : primary;
}

Color get amPale => pale(const Color(0xFFEAF2F9));

/// خلفية فاتحة تصبح داكنة بالوضع الليلي.
Color pale(Color light) =>
    darkMode ? Color.lerp(light, const Color(0xFF1B232E), 0.84)! : light;

Color get mutedColor => darkMode ? Colors.white70 : Colors.black54;

ThemeData buildTheme() {
  final palette = palettes[paletteIndex];
  final brightness = darkMode ? Brightness.dark : Brightness.light;
  final button = FilledButton.styleFrom(
    backgroundColor: palette.accent,
    foregroundColor: const Color(0xFF1B1B1B),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Cairo',
    colorScheme: ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
    ),
    scaffoldBackgroundColor:
        darkMode ? const Color(0xFF10151C) : const Color(0xFFF4F6F8),
    appBarTheme: AppBarTheme(
      backgroundColor: darkMode ? const Color(0xFF1B232E) : Colors.white,
      foregroundColor: amColor,
      elevation: 1,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(style: button),
    elevatedButtonTheme: ElevatedButtonThemeData(style: button),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
  );
}
