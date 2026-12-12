import 'package:flutter/material.dart';

import '../../core/platform/platform_bridge.dart';

class AppTheme {
  static const Color brandBlue = Color(0xFF1F53A8);
  static const Color brandEmerald = Color(0xFF16A34A);
  static const Color brandAmber = Color(0xFFF59E0B);
  static const Color brandRed = Color(0xFFDC2626);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color sidebarBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF151B26) : const Color(0xFFF3F5F8);

  static Color topBarBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF18202D) : const Color(0xFFEFF3F8);

  static Color listBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF10151F) : Colors.white;

  static Color canvasBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF0C1018) : const Color(0xFFF6F7FA);

  static Color borderColor(BuildContext context) =>
      isDark(context) ? const Color(0xFF283244) : const Color(0xFFE5E8EE);

  static Color selectedTileBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF1D2C49) : const Color(0xFFE8EFFB);

  static String? get _defaultFontFamily =>
      PlatformBridge.isWindows ? 'Microsoft YaHei UI' : null;

  static List<String>? get _defaultFontFamilyFallback =>
      PlatformBridge.isWindows
          ? const ['Microsoft YaHei UI', 'Microsoft YaHei', 'Segoe UI']
          : null;

  static final ThemeData _lightTheme = _buildLight();
  static final ThemeData _darkTheme = _buildDark();

  static ThemeData light() => _lightTheme;

  static ThemeData _buildLight() {
    final scheme = ColorScheme.fromSeed(
      seedColor: brandBlue,
      primary: brandBlue,
      brightness: Brightness.light,
      surface: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: _defaultFontFamily,
      fontFamilyFallback: _defaultFontFamilyFallback,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF6F7FA),
      dividerColor: const Color(0xFFE5E8EE),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: Color(0xFFEFF3F8),
        foregroundColor: Color(0xFF1E293B),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFE5E8EE)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFD5DCE6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFD5DCE6)),
        ),
      ),
    );
  }

  static ThemeData dark() => _darkTheme;

  static ThemeData _buildDark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4C8DFF),
      brightness: Brightness.dark,
      surface: const Color(0xFF151B26),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: _defaultFontFamily,
      fontFamilyFallback: _defaultFontFamilyFallback,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF0C1018),
      dividerColor: const Color(0xFF283244),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: Color(0xFF151B26),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: const Color(0xFF1A2232),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFF283244)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1A2232),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
    );
  }
}
