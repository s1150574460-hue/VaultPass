import 'package:flutter/widgets.dart';

/// Supported UI languages for VaultPass.
enum AppLanguage {
  system('system', null, ''),
  zhHans('zh_Hans', Locale('zh'), '简体中文'),
  zhHant(
    'zh_Hant',
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    '繁體中文',
  ),
  en('en', Locale('en'), 'English'),
  ja('ja', Locale('ja'), '日本語'),
  ko('ko', Locale('ko'), '한국어'),
  es('es', Locale('es'), 'Español'),
  fr('fr', Locale('fr'), 'Français'),
  de('de', Locale('de'), 'Deutsch');

  const AppLanguage(this.storageKey, this.locale, this.nativeName);

  final String storageKey;
  final Locale? locale;
  final String nativeName;

  static AppLanguage fromStorageKey(String? key) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.storageKey == key,
      orElse: () => AppLanguage.system,
    );
  }

  /// Resolves OS preferred locales to one of the supported locales,
  /// distinguishing Simplified vs Traditional Chinese properly.
  static Locale resolveSupportedLocale(
    List<Locale>? preferredLocales,
    Iterable<Locale> supportedLocales,
  ) {
    for (final preferred in preferredLocales ?? const <Locale>[]) {
      final code = preferred.languageCode.toLowerCase();
      if (code == 'zh') {
        final script = preferred.scriptCode?.toLowerCase();
        if (script == 'hans') {
          return const Locale('zh');
        }
        final country = preferred.countryCode?.toUpperCase();
        if (script == 'hant' ||
            country == 'TW' ||
            country == 'HK' ||
            country == 'MO') {
          return const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
          );
        }
        return const Locale('zh');
      }
      if (const {'en', 'ja', 'ko', 'es', 'fr', 'de'}.contains(code)) {
        return Locale(code);
      }
    }
    return const Locale('en');
  }
}
