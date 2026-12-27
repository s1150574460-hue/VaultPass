import 'package:flutter/material.dart';

/// User-selectable brand accent color presets for VaultPass.
enum VaultAccentPreset {
  vaultBlue(
    storageKey: 'blue',
    lightPrimary: Color(0xFF1D4ED8),
    darkPrimary: Color(0xFF60A5FA),
    gradientStart: Color(0xFF2563EB),
    gradientEnd: Color(0xFF1E40AF),
  ),
  indigo(
    storageKey: 'indigo',
    lightPrimary: Color(0xFF4F46E5),
    darkPrimary: Color(0xFF818CF8),
    gradientStart: Color(0xFF6366F1),
    gradientEnd: Color(0xFF4338CA),
  ),
  emerald(
    storageKey: 'emerald',
    lightPrimary: Color(0xFF059669),
    darkPrimary: Color(0xFF34D399),
    gradientStart: Color(0xFF10B981),
    gradientEnd: Color(0xFF047857),
  ),
  teal(
    storageKey: 'teal',
    lightPrimary: Color(0xFF0D9488),
    darkPrimary: Color(0xFF2DD4BF),
    gradientStart: Color(0xFF14B8A6),
    gradientEnd: Color(0xFF0F766E),
  );

  const VaultAccentPreset({
    required this.storageKey,
    required this.lightPrimary,
    required this.darkPrimary,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final String storageKey;
  final Color lightPrimary;
  final Color darkPrimary;
  final Color gradientStart;
  final Color gradientEnd;

  Color primaryFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkPrimary : lightPrimary;

  List<Color> get gradient => [gradientStart, gradientEnd];

  static VaultAccentPreset fromStorageKey(String? key) {
    for (final preset in VaultAccentPreset.values) {
      if (preset.storageKey == key) return preset;
    }
    return VaultAccentPreset.vaultBlue;
  }
}

/// Design system tokens inspired by shadcn/Linear/1Password aesthetics.
@immutable
class VaultThemeTokens extends ThemeExtension<VaultThemeTokens> {
  const VaultThemeTokens({
    required this.isDark,
    required this.preset,
    required this.canvasBg,
    required this.sidebarBg,
    required this.topBarBg,
    required this.listBg,
    required this.cardBg,
    required this.elevatedBg,
    required this.inputBg,
    required this.subtleSurfaceBg,
    required this.borderSubtle,
    required this.borderStrong,
    required this.hoverBg,
    required this.pressedBg,
    required this.selectedBg,
    required this.selectedBorder,
    required this.accent,
    required this.accentGradientStart,
    required this.accentGradientEnd,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.info,
    required this.infoBg,
    required this.pwdAlphaColor,
    required this.pwdDigitColor,
    required this.pwdSymbolColor,
    required this.popoverShadow,
    required this.dialogShadow,
  });

  static const double radiusSm = 6.0;
  static const double radiusMd = 8.0;
  static const double radiusLg = 12.0;
  static const double radiusXl = 16.0;
  static const double paneHeaderHeight = 52.0;

  final bool isDark;
  final VaultAccentPreset preset;

  // 4-tier surface hierarchy
  final Color canvasBg;
  final Color sidebarBg;
  final Color topBarBg;
  final Color listBg;
  final Color cardBg;
  final Color elevatedBg;
  final Color inputBg;
  final Color subtleSurfaceBg;

  // Borders & interaction states
  final Color borderSubtle;
  final Color borderStrong;
  final Color hoverBg;
  final Color pressedBg;
  final Color selectedBg;
  final Color selectedBorder;

  // Brand accent
  final Color accent;
  final Color accentGradientStart;
  final Color accentGradientEnd;

  // Semantic colors + soft container backgrounds
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;
  final Color info;
  final Color infoBg;

  // Password syntax highlighting colors
  final Color pwdAlphaColor;
  final Color pwdDigitColor;
  final Color pwdSymbolColor;

  // Elevation shadows
  final List<BoxShadow> popoverShadow;
  final List<BoxShadow> dialogShadow;

  List<Color> get accentGradient => [accentGradientStart, accentGradientEnd];

  factory VaultThemeTokens.light({
    VaultAccentPreset preset = VaultAccentPreset.vaultBlue,
  }) {
    final accent = preset.lightPrimary;
    return VaultThemeTokens(
      isDark: false,
      preset: preset,
      canvasBg: const Color(0xFFF8FAFC),
      sidebarBg: const Color(0xFFF1F5F9),
      topBarBg: const Color(0xFFF8FAFC),
      listBg: const Color(0xFFFFFFFF),
      cardBg: const Color(0xFFFFFFFF),
      elevatedBg: const Color(0xFFFFFFFF),
      inputBg: const Color(0xFFFFFFFF),
      subtleSurfaceBg: const Color(0xFFF1F5F9),
      borderSubtle: const Color(0xFFE2E8F0),
      borderStrong: const Color(0xFFCBD5E1),
      hoverBg: const Color(0x0A0F172A), // ~4% Slate-900
      pressedBg: const Color(0x140F172A), // ~8% Slate-900
      selectedBg: accent.withValues(alpha: 0.10),
      selectedBorder: accent.withValues(alpha: 0.30),
      accent: accent,
      accentGradientStart: preset.gradientStart,
      accentGradientEnd: preset.gradientEnd,
      success: const Color(0xFF15803D),
      successBg: const Color(0xFFDCFCE7),
      warning: const Color(0xFFB45309),
      warningBg: const Color(0xFFFEF3C7),
      danger: const Color(0xFFDC2626),
      dangerBg: const Color(0xFFFEE2E2),
      info: const Color(0xFF0369A1),
      infoBg: const Color(0xFFE0F2FE),
      pwdAlphaColor: const Color(0xFF0F172A),
      pwdDigitColor: accent,
      pwdSymbolColor: const Color(0xFFD97706),
      popoverShadow: const [
        BoxShadow(
          color: Color(0x1A0F172A),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
        BoxShadow(
          color: Color(0x0A0F172A),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
      dialogShadow: const [
        BoxShadow(
          color: Color(0x240F172A),
          blurRadius: 32,
          offset: Offset(0, 14),
        ),
        BoxShadow(
          color: Color(0x0D0F172A),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  factory VaultThemeTokens.dark({
    VaultAccentPreset preset = VaultAccentPreset.vaultBlue,
  }) {
    final accent = preset.darkPrimary;
    return VaultThemeTokens(
      isDark: true,
      preset: preset,
      canvasBg: const Color(0xFF0B0F17),
      sidebarBg: const Color(0xFF111723),
      topBarBg: const Color(0xFF111723),
      listBg: const Color(0xFF0E131D),
      cardBg: const Color(0xFF161E2E),
      elevatedBg: const Color(0xFF1D273B),
      inputBg: const Color(0xFF121927),
      subtleSurfaceBg: const Color(0xFF1A2334),
      borderSubtle: const Color(0xFF243044),
      borderStrong: const Color(0xFF334155),
      hoverBg: const Color(0x0DFFFFFF), // ~5%
      pressedBg: const Color(0x17FFFFFF), // ~9%
      selectedBg: accent.withValues(alpha: 0.18),
      selectedBorder: accent.withValues(alpha: 0.42),
      accent: accent,
      accentGradientStart: preset.gradientStart,
      accentGradientEnd: preset.gradientEnd,
      success: const Color(0xFF4ADE80),
      successBg: const Color(0xFF14532D),
      warning: const Color(0xFFFBBF24),
      warningBg: const Color(0xFF78350F),
      danger: const Color(0xFFF87171),
      dangerBg: const Color(0xFF7F1D1D),
      info: const Color(0xFF38BDF8),
      infoBg: const Color(0xFF0C4A6E),
      pwdAlphaColor: const Color(0xFFF1F5F9),
      pwdDigitColor: accent,
      pwdSymbolColor: const Color(0xFFFBBF24),
      popoverShadow: const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ],
      dialogShadow: const [
        BoxShadow(
          color: Color(0x80000000),
          blurRadius: 36,
          offset: Offset(0, 16),
        ),
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 10,
          offset: Offset(0, 4),
        ),
      ],
    );
  }

  @override
  VaultThemeTokens copyWith({
    bool? isDark,
    VaultAccentPreset? preset,
    Color? canvasBg,
    Color? sidebarBg,
    Color? topBarBg,
    Color? listBg,
    Color? cardBg,
    Color? elevatedBg,
    Color? inputBg,
    Color? subtleSurfaceBg,
    Color? borderSubtle,
    Color? borderStrong,
    Color? hoverBg,
    Color? pressedBg,
    Color? selectedBg,
    Color? selectedBorder,
    Color? accent,
    Color? accentGradientStart,
    Color? accentGradientEnd,
    Color? success,
    Color? successBg,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
    Color? info,
    Color? infoBg,
    Color? pwdAlphaColor,
    Color? pwdDigitColor,
    Color? pwdSymbolColor,
    List<BoxShadow>? popoverShadow,
    List<BoxShadow>? dialogShadow,
  }) {
    return VaultThemeTokens(
      isDark: isDark ?? this.isDark,
      preset: preset ?? this.preset,
      canvasBg: canvasBg ?? this.canvasBg,
      sidebarBg: sidebarBg ?? this.sidebarBg,
      topBarBg: topBarBg ?? this.topBarBg,
      listBg: listBg ?? this.listBg,
      cardBg: cardBg ?? this.cardBg,
      elevatedBg: elevatedBg ?? this.elevatedBg,
      inputBg: inputBg ?? this.inputBg,
      subtleSurfaceBg: subtleSurfaceBg ?? this.subtleSurfaceBg,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      hoverBg: hoverBg ?? this.hoverBg,
      pressedBg: pressedBg ?? this.pressedBg,
      selectedBg: selectedBg ?? this.selectedBg,
      selectedBorder: selectedBorder ?? this.selectedBorder,
      accent: accent ?? this.accent,
      accentGradientStart: accentGradientStart ?? this.accentGradientStart,
      accentGradientEnd: accentGradientEnd ?? this.accentGradientEnd,
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      info: info ?? this.info,
      infoBg: infoBg ?? this.infoBg,
      pwdAlphaColor: pwdAlphaColor ?? this.pwdAlphaColor,
      pwdDigitColor: pwdDigitColor ?? this.pwdDigitColor,
      pwdSymbolColor: pwdSymbolColor ?? this.pwdSymbolColor,
      popoverShadow: popoverShadow ?? this.popoverShadow,
      dialogShadow: dialogShadow ?? this.dialogShadow,
    );
  }

  @override
  VaultThemeTokens lerp(covariant VaultThemeTokens? other, double t) {
    if (other == null) return this;
    return VaultThemeTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      preset: t < 0.5 ? preset : other.preset,
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t)!,
      sidebarBg: Color.lerp(sidebarBg, other.sidebarBg, t)!,
      topBarBg: Color.lerp(topBarBg, other.topBarBg, t)!,
      listBg: Color.lerp(listBg, other.listBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      elevatedBg: Color.lerp(elevatedBg, other.elevatedBg, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      subtleSurfaceBg: Color.lerp(subtleSurfaceBg, other.subtleSurfaceBg, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      hoverBg: Color.lerp(hoverBg, other.hoverBg, t)!,
      pressedBg: Color.lerp(pressedBg, other.pressedBg, t)!,
      selectedBg: Color.lerp(selectedBg, other.selectedBg, t)!,
      selectedBorder: Color.lerp(selectedBorder, other.selectedBorder, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentGradientStart:
          Color.lerp(accentGradientStart, other.accentGradientStart, t)!,
      accentGradientEnd:
          Color.lerp(accentGradientEnd, other.accentGradientEnd, t)!,
      success: Color.lerp(success, other.success, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      pwdAlphaColor: Color.lerp(pwdAlphaColor, other.pwdAlphaColor, t)!,
      pwdDigitColor: Color.lerp(pwdDigitColor, other.pwdDigitColor, t)!,
      pwdSymbolColor: Color.lerp(pwdSymbolColor, other.pwdSymbolColor, t)!,
      popoverShadow: BoxShadow.lerpList(popoverShadow, other.popoverShadow, t) ??
          popoverShadow,
      dialogShadow:
          BoxShadow.lerpList(dialogShadow, other.dialogShadow, t) ??
              dialogShadow,
    );
  }
}

final VaultThemeTokens _fallbackLightTokens = VaultThemeTokens.light();
final VaultThemeTokens _fallbackDarkTokens = VaultThemeTokens.dark();

/// Safe lookup helper that falls back gracefully in bare `MaterialApp` widget tests.
extension VaultThemeContext on BuildContext {
  VaultThemeTokens get vpTokens {
    final theme = Theme.of(this);
    final ext = theme.extension<VaultThemeTokens>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark
        ? _fallbackDarkTokens
        : _fallbackLightTokens;
  }
}
