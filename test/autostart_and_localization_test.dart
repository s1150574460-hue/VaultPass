import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/settings_screen.dart';
import 'package:vaultpass/ui/widgets/vp_components.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  _TestSettingsNotifier({
    required this.initial,
  });

  final AppSettingsState initial;
  bool launchAtStartupResult = true;
  final List<bool> launchAtStartupCalls = [];

  @override
  AppSettingsState build() => initial;

  @override
  Future<void> setLanguage(AppLanguage language) async {
    state = state.copyWith(language: language);
  }

  @override
  Future<bool> setLaunchAtStartup(bool enabled) async {
    launchAtStartupCalls.add(enabled);
    if (!launchAtStartupResult) return false;
    state = state.copyWith(launchAtStartup: enabled);
    return true;
  }
}

class _IdleSessionNotifier extends VaultSessionNotifier {
  @override
  VaultSessionState build() =>
      const VaultSessionState(phase: VaultScreenPhase.locked);
}

Set<String> _extractPlaceholders(String value) {
  final matches = RegExp(r'\{([A-Za-z0-9_]+)\}').allMatches(value);
  return matches.map((m) => m.group(1)!).toSet();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const windowsChannel = MethodChannel('com.vaultpass.app/windows_native');

  group('ARB localization completeness', () {
    test('all 8 ARB files have identical message keys and placeholders', () {
      const locales = [
        'zh',
        'zh_Hant',
        'en',
        'ja',
        'ko',
        'es',
        'fr',
        'de',
      ];
      final parsedByLocale = <String, Map<String, dynamic>>{};
      for (final loc in locales) {
        final file = File('lib/l10n/app_$loc.arb');
        expect(file.existsSync(), isTrue, reason: 'Missing ARB for $loc');
        final decoded =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        parsedByLocale[loc] = decoded;
      }

      final template = parsedByLocale['zh']!;
      final templateKeys = template.keys
          .where((k) => !k.startsWith('@') && k != '@@locale')
          .toSet();
      expect(templateKeys, isNotEmpty);

      for (final loc in locales) {
        final current = parsedByLocale[loc]!;
        final keys = current.keys
            .where((k) => !k.startsWith('@') && k != '@@locale')
            .toSet();
        expect(
          keys,
          equals(templateKeys),
          reason: 'Key mismatch in app_$loc.arb',
        );

        for (final key in templateKeys) {
          final value = current[key];
          expect(value, isA<String>(), reason: '$loc.$key must be String');
          expect(
            (value as String).trim(),
            isNotEmpty,
            reason: '$loc.$key must not be empty',
          );
          final expectedPlaceholders =
              _extractPlaceholders(template[key] as String);
          final actualPlaceholders = _extractPlaceholders(value);
          expect(
            actualPlaceholders,
            equals(expectedPlaceholders),
            reason: 'Placeholder mismatch for $loc.$key',
          );
        }
      }
    });

    test('lookupAppLocalizations loads all 8 supported locales', () {
      for (final loc in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(loc);
        expect(l10n.settingsTitle, isNotEmpty);
        expect(l10n.settingsLanguage, isNotEmpty);
        expect(l10n.settingsLaunchAtStartup, isNotEmpty);
      }
    });
  });

  group('AppLanguage storage and OS locale resolution', () {
    test('fromStorageKey parses known values and falls back to system', () {
      for (final lang in AppLanguage.values) {
        expect(AppLanguage.fromStorageKey(lang.storageKey), lang);
      }
      expect(AppLanguage.fromStorageKey(null), AppLanguage.system);
      expect(AppLanguage.fromStorageKey('unknown_lang'), AppLanguage.system);
    });

    test('resolveSupportedLocale maps OS locales and Chinese variants cleanly',
        () {
      expect(
        AppLanguage.resolveSupportedLocale(
          const [Locale('zh', 'CN')],
          AppLocalizations.supportedLocales,
        ),
        const Locale('zh'),
      );
      for (final trad in const [
        Locale('zh', 'TW'),
        Locale('zh', 'HK'),
        Locale('zh', 'MO'),
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ]) {
        expect(
          AppLanguage.resolveSupportedLocale(
            [trad],
            AppLocalizations.supportedLocales,
          ),
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        );
      }
      for (final pair in const [
        (Locale('en', 'US'), Locale('en')),
        (Locale('ja', 'JP'), Locale('ja')),
        (Locale('ko', 'KR'), Locale('ko')),
        (Locale('es', 'ES'), Locale('es')),
        (Locale('fr', 'FR'), Locale('fr')),
        (Locale('de', 'DE'), Locale('de')),
      ]) {
        expect(
          AppLanguage.resolveSupportedLocale(
            [pair.$1],
            AppLocalizations.supportedLocales,
          ),
          pair.$2,
        );
      }
      expect(
        AppLanguage.resolveSupportedLocale(
          const [Locale('pt', 'BR')],
          AppLocalizations.supportedLocales,
        ),
        const Locale('en'),
      );
    });
  });

  group('Windows autostart and tray label PlatformBridge', () {
    test('invokes getLaunchAtStartup, setLaunchAtStartup, and setTrayMenuLabels',
        () async {
      if (!Platform.isWindows) return;

      final calls = <MethodCall>[];
      var enabledState = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'getLaunchAtStartup':
            return enabledState;
          case 'setLaunchAtStartup':
            final args = Map<String, dynamic>.from(call.arguments as Map);
            enabledState = args['enabled'] as bool;
            return true;
          case 'setTrayMenuLabels':
            return true;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(windowsChannel, null);
      });

      expect(await PlatformBridge.getWindowsLaunchAtStartup(), isFalse);
      expect(await PlatformBridge.setWindowsLaunchAtStartup(true), isTrue);
      expect(await PlatformBridge.getWindowsLaunchAtStartup(), isTrue);

      await PlatformBridge.setWindowsTrayMenuLabels(
        showMain: 'Show VaultPass',
        assistant: 'Floating Assistant',
        lock: 'Lock Now',
        exit: 'Exit',
      );

      expect(calls.map((c) => c.method).toList(), [
        'getLaunchAtStartup',
        'setLaunchAtStartup',
        'getLaunchAtStartup',
        'setTrayMenuLabels',
      ]);
      expect(
        Map<String, dynamic>.from(calls[1].arguments as Map)['enabled'],
        isTrue,
      );
      expect(Map<String, dynamic>.from(calls[3].arguments as Map), {
        'showMain': 'Show VaultPass',
        'assistant': 'Floating Assistant',
        'lock': 'Lock Now',
        'exit': 'Exit',
      });
    });
  });

  group('SettingsNotifier persistence for language and autostart', () {
    test('persists language and syncs Windows launchAtStartup with native check',
        () async {
      SharedPreferences.setMockInitialValues({
        'settings_app_language': 'ja',
        'settings_launch_at_startup': false,
      });

      final nativeCalls = <MethodCall>[];
      var nativeReturnOnSet = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        nativeCalls.add(call);
        switch (call.method) {
          case 'getLaunchAtStartup':
            return true;
          case 'setLaunchAtStartup':
            return nativeReturnOnSet;
          case 'setTrayBehavior':
          case 'setAssistantHotkey':
            return true;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(windowsChannel, null);
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Trigger build and wait for async _load() to complete.
      container.read(settingsProvider);
      for (var i = 0; i < 20; i++) {
        if (container.read(settingsProvider).loaded) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      final loaded = container.read(settingsProvider);
      expect(loaded.loaded, isTrue);
      expect(loaded.language, AppLanguage.ja);
      if (Platform.isWindows) {
        expect(loaded.launchAtStartup, isTrue);
      }

      final notifier = container.read(settingsProvider.notifier);
      await notifier.setLanguage(AppLanguage.fr);
      expect(container.read(settingsProvider).language, AppLanguage.fr);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('settings_app_language'), 'fr');

      if (Platform.isWindows) {
        // Failed native write keeps previous state.
        nativeReturnOnSet = false;
        expect(await notifier.setLaunchAtStartup(false), isFalse);
        expect(container.read(settingsProvider).launchAtStartup, isTrue);

        // Successful native write updates state and persists.
        nativeReturnOnSet = true;
        expect(await notifier.setLaunchAtStartup(false), isTrue);
        expect(container.read(settingsProvider).launchAtStartup, isFalse);
        expect(prefs.getBool('settings_launch_at_startup'), isFalse);
      }
    });
  });

  group('SettingsScreen UI tests', () {
    Widget buildTestApp(_TestSettingsNotifier settingsNotifier) {
      return ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => settingsNotifier),
          vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final appLanguage =
                ref.watch(settingsProvider.select((s) => s.language));
            return MaterialApp(
              locale: appLanguage.locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              localeListResolutionCallback: AppLanguage.resolveSupportedLocale,
              home: const SettingsScreen(isDialog: false),
            );
          },
        ),
      );
    }

    testWidgets(
        'language dropdown lists Follow System + 8 languages and switches live UI locale',
        (tester) async {
      final settingsNotifier = _TestSettingsNotifier(
        initial: AppSettingsState(
          loaded: true,
          language: AppLanguage.zhHans,
        ),
      );
      await tester.pumpWidget(buildTestApp(settingsNotifier));
      await tester.pumpAndSettle();

      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      expect(find.text(zhL10n.settingsTitleSync), findsOneWidget);

      final dropdown = find.byType(VpDropdownBox<AppLanguage>);
      await tester.scrollUntilVisible(
        dropdown,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      expect(find.text(zhL10n.languageFollowSystem), findsWidgets);
      for (final lang
          in AppLanguage.values.where((l) => l != AppLanguage.system)) {
        expect(find.text(lang.nativeName), findsWidgets);
      }

      // Select English and verify live re-localization.
      await tester.tap(find.text(AppLanguage.en.nativeName).last);
      await tester.pumpAndSettle();

      final enL10n = lookupAppLocalizations(const Locale('en'));
      expect(settingsNotifier.state.language, AppLanguage.en);
      expect(find.text(enL10n.settingsTitleSync), findsOneWidget);
      expect(find.text(enL10n.settingsLanguage), findsOneWidget);
    });

    testWidgets(
        'dialog layout Launch at Startup switch updates state and shows error SnackBar on failure',
        (tester) async {
      if (!Platform.isWindows) return;

      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settingsNotifier = _TestSettingsNotifier(
        initial: AppSettingsState(
          loaded: true,
          language: AppLanguage.zhHans,
          launchAtStartup: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => settingsNotifier),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SettingsScreen(isDialog: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      expect(find.text(zhL10n.settingsLaunchAtStartup), findsOneWidget);

      // Success toggle -> true
      final launchRow = find.ancestor(
        of: find.text(zhL10n.settingsLaunchAtStartup),
        matching: find.byType(Row),
      );
      final launchSwitch = find.descendant(
        of: launchRow.first,
        matching: find.byType(Switch),
      );
      await tester.tap(launchSwitch);
      await tester.pumpAndSettle();

      expect(settingsNotifier.launchAtStartupCalls, [true]);
      expect(settingsNotifier.state.launchAtStartup, isTrue);

      // Failed toggle -> shows error SnackBar and keeps state unchanged
      settingsNotifier.launchAtStartupResult = false;
      await tester.tap(launchSwitch);
      await tester.pumpAndSettle();

      expect(settingsNotifier.launchAtStartupCalls, [true, false]);
      expect(settingsNotifier.state.launchAtStartup, isTrue);
      expect(find.text(zhL10n.settingsLaunchAtStartupFailed), findsOneWidget);
    });

    testWidgets(
        'dialog layout Appearance section switches language dropdown live',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settingsNotifier = _TestSettingsNotifier(
        initial: AppSettingsState(
          loaded: true,
          language: AppLanguage.zhHans,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => settingsNotifier),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              final appLanguage =
                  ref.watch(settingsProvider.select((s) => s.language));
              return MaterialApp(
                locale: appLanguage.locale,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                localeListResolutionCallback:
                    AppLanguage.resolveSupportedLocale,
                home: const Scaffold(body: SettingsScreen(isDialog: true)),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      await tester.tap(find.text(zhL10n.settingsSectionAppearance));
      await tester.pumpAndSettle();

      final dropdown = find.byType(VpDropdownBox<AppLanguage>);
      expect(dropdown, findsOneWidget);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppLanguage.ja.nativeName).last);
      await tester.pumpAndSettle();

      final jaL10n = lookupAppLocalizations(const Locale('ja'));
      expect(settingsNotifier.state.language, AppLanguage.ja);
      expect(find.text(jaL10n.settingsTitle), findsOneWidget);
      expect(find.text(jaL10n.settingsLanguage), findsOneWidget);
    });
  });
}
