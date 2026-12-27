import 'package:flutter/material.dart';

import '../../core/platform/platform_bridge.dart';
import 'vault_theme_tokens.dart';

export 'vault_theme_tokens.dart';

class AppTheme {
  static const Color brandBlue = Color(0xFF1D4ED8);
  static const Color brandEmerald = Color(0xFF15803D);
  static const Color brandAmber = Color(0xFFD97706);
  static const Color brandRed = Color(0xFFDC2626);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color sidebarBg(BuildContext context) => context.vpTokens.sidebarBg;

  static Color topBarBg(BuildContext context) => context.vpTokens.topBarBg;

  static Color listBg(BuildContext context) => context.vpTokens.listBg;

  static Color canvasBg(BuildContext context) => context.vpTokens.canvasBg;

  static Color borderColor(BuildContext context) =>
      context.vpTokens.borderSubtle;

  static Color selectedTileBg(BuildContext context) =>
      context.vpTokens.selectedBg;

  static String? get _defaultFontFamily =>
      PlatformBridge.isWindows ? 'Microsoft YaHei UI' : null;

  static List<String>? get _defaultFontFamilyFallback =>
      PlatformBridge.isWindows
          ? const ['Microsoft YaHei UI', 'Microsoft YaHei', 'Segoe UI']
          : null;

  static TextStyle monoStyle(
    BuildContext context, {
    double fontSize = 14,
    FontWeight? fontWeight,
    double? letterSpacing,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: PlatformBridge.isWindows ? 'Cascadia Mono' : 'monospace',
      fontFamilyFallback: const [
        'Cascadia Mono',
        'Consolas',
        'SF Mono',
        'Menlo',
        'monospace',
      ],
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static final Map<VaultAccentPreset, ThemeData> _lightCache = {};
  static final Map<VaultAccentPreset, ThemeData> _darkCache = {};

  static ThemeData light({
    VaultAccentPreset accent = VaultAccentPreset.vaultBlue,
  }) =>
      _lightCache.putIfAbsent(accent, () => _buildTheme(Brightness.light, accent));

  static ThemeData dark({
    VaultAccentPreset accent = VaultAccentPreset.vaultBlue,
  }) =>
      _darkCache.putIfAbsent(accent, () => _buildTheme(Brightness.dark, accent));

  static ThemeData _buildTheme(
    Brightness brightness,
    VaultAccentPreset accentPreset,
  ) {
    final isDarkMode = brightness == Brightness.dark;
    final tokens = isDarkMode
        ? VaultThemeTokens.dark(preset: accentPreset)
        : VaultThemeTokens.light(preset: accentPreset);
    final primary = tokens.accent;

    final baseScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      surface: tokens.cardBg,
    );
    final scheme = baseScheme.copyWith(
      primary: primary,
      onPrimary: isDarkMode ? const Color(0xFF061326) : Colors.white,
      primaryContainer: tokens.selectedBg,
      onPrimaryContainer: isDarkMode ? primary : primary,
      surface: tokens.cardBg,
      surfaceContainerLowest: isDarkMode ? tokens.listBg : Colors.white,
      surfaceContainerLow: tokens.sidebarBg,
      surfaceContainer: tokens.cardBg,
      surfaceContainerHigh: tokens.subtleSurfaceBg,
      surfaceContainerHighest: isDarkMode
          ? const Color(0xFF232F44)
          : const Color(0xFFE2E8F0),
      outline: tokens.borderStrong,
      outlineVariant: tokens.borderSubtle,
      error: tokens.danger,
      errorContainer: tokens.dangerBg,
      onErrorContainer: isDarkMode ? const Color(0xFFFECACA) : const Color(0xFF991B1B),
    );

    final buttonRadius = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
      borderSide: BorderSide(color: tokens.borderStrong),
    );
    final onSurface = scheme.onSurface;
    final onSurfaceVariant = scheme.onSurfaceVariant;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _defaultFontFamily,
      fontFamilyFallback: _defaultFontFamilyFallback,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvasBg,
      canvasColor: tokens.canvasBg,
      dividerColor: tokens.borderSubtle,
      hoverColor: tokens.hoverBg,
      highlightColor: tokens.pressedBg,
      splashColor: tokens.pressedBg,
      splashFactory: PlatformBridge.isDesktop ? InkRipple.splashFactory : null,
      extensions: [tokens],
      dividerTheme: DividerThemeData(
        color: tokens.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: tokens.topBarBg,
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        shape: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: tokens.cardBg,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.inputBg,
        hintStyle: TextStyle(
          fontSize: 13.5,
          color: onSurfaceVariant.withValues(alpha: 0.72),
        ),
        labelStyle: TextStyle(fontSize: 13.5, color: onSurfaceVariant),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          borderSide: BorderSide(color: tokens.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          borderSide: BorderSide(color: tokens.danger, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          minimumSize: const Size(0, 38),
          shape: buttonRadius,
          textStyle: TextStyle(
            fontFamily: _defaultFontFamily,
            fontFamilyFallback: _defaultFontFamilyFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          minimumSize: const Size(0, 38),
          side: BorderSide(color: tokens.borderStrong),
          shape: buttonRadius,
          foregroundColor: onSurface,
          textStyle: TextStyle(
            fontFamily: _defaultFontFamily,
            fontFamilyFallback: _defaultFontFamilyFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: buttonRadius,
          textStyle: TextStyle(
            fontFamily: _defaultFontFamily,
            fontFamilyFallback: _defaultFontFamilyFallback,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
          ),
          hoverColor: tokens.hoverBg,
          highlightColor: tokens.pressedBg,
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 10,
        backgroundColor: tokens.elevatedBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusLg),
          side: BorderSide(color: tokens.borderSubtle),
        ),
        titleTextStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 8,
        backgroundColor: tokens.elevatedBg,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: tokens.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(VaultThemeTokens.radiusXl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        position: PopupMenuPosition.under,
        elevation: 8,
        color: tokens.elevatedBg,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: isDarkMode ? 0.5 : 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: tokens.borderSubtle),
        ),
        textStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 13.5,
          color: onSurface,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        backgroundColor:
            isDarkMode ? const Color(0xFF263349) : const Color(0xFF0F172A),
        contentTextStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 13,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: isDarkMode
              ? BorderSide(color: tokens.borderStrong)
              : BorderSide.none,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return isDarkMode ? const Color(0xFF0B0F17) : Colors.white;
          }
          return isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return tokens.subtleSurfaceBg;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return tokens.borderStrong;
        }),
      ),
      chipTheme: ChipThemeData(
        elevation: 0,
        pressElevation: 0,
        backgroundColor: tokens.subtleSurfaceBg,
        selectedColor: tokens.selectedBg,
        side: BorderSide(color: tokens.borderSubtle),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
        ),
        labelStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 12.5,
          color: onSurface,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(buttonRadius),
          side: WidgetStatePropertyAll(BorderSide(color: tokens.borderStrong)),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return tokens.selectedBg;
            }
            return tokens.inputBg;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primary;
            return onSurfaceVariant;
          }),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: tokens.borderSubtle,
        thumbColor: primary,
        overlayColor: primary.withValues(alpha: 0.14),
        trackHeight: 4,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: tokens.topBarBg,
        indicatorColor: tokens.selectedBg,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: _defaultFontFamily,
            fontFamilyFallback: _defaultFontFamilyFallback,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 20,
            color: selected ? primary : onSurfaceVariant,
          );
        }),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(6),
        thickness: const WidgetStatePropertyAll(6),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)) {
            return tokens.borderStrong;
          }
          return tokens.borderSubtle.withValues(alpha: 0.85);
        }),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isDarkMode ? const Color(0xFF263349) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusSm),
          border: isDarkMode ? Border.all(color: tokens.borderStrong) : null,
        ),
        textStyle: TextStyle(
          fontFamily: _defaultFontFamily,
          fontFamilyFallback: _defaultFontFamilyFallback,
          fontSize: 12,
          color: Colors.white,
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusMd),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: isDarkMode ? const Color(0xFF061326) : Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VaultThemeTokens.radiusLg),
        ),
      ),
    );
  }
}
