import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/password_generator_screen.dart';
import 'package:vaultpass/ui/screens/settings_screen.dart';
import 'package:vaultpass/ui/theme/app_theme.dart';
import 'package:vaultpass/ui/widgets/category_icon.dart';
import 'package:vaultpass/ui/widgets/sidebar_nav.dart';
import 'package:vaultpass/ui/widgets/vp_components.dart';

class _LoadedSettingsNotifier extends SettingsNotifier {
  @override
  AppSettingsState build() => AppSettingsState(loaded: true);
}

class _FixedSessionNotifier extends VaultSessionNotifier {
  _FixedSessionNotifier(this._initial);
  final VaultSessionState _initial;

  @override
  VaultSessionState build() => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VaultThemeTokens & AppTheme', () {
    test('attaches VaultThemeTokens for all accent presets in light and dark',
        () {
      for (final preset in VaultAccentPreset.values) {
        final light = AppTheme.light(accent: preset);
        final dark = AppTheme.dark(accent: preset);
        final lightTokens = light.extension<VaultThemeTokens>();
        final darkTokens = dark.extension<VaultThemeTokens>();

        expect(lightTokens, isNotNull);
        expect(darkTokens, isNotNull);
        expect(lightTokens!.isDark, isFalse);
        expect(darkTokens!.isDark, isTrue);
        expect(lightTokens.preset, preset);
        expect(darkTokens.preset, preset);
        expect(light.colorScheme.primary, preset.lightPrimary);
        expect(dark.colorScheme.primary, preset.darkPrimary);
        expect(lightTokens.canvasBg, isNot(lightTokens.sidebarBg));
        expect(darkTokens.canvasBg, isNot(darkTokens.cardBg));
        expect(darkTokens.cardBg, isNot(darkTokens.elevatedBg));
      }
    });

    test('fromStorageKey defaults unknown keys to vaultBlue', () {
      expect(
        VaultAccentPreset.fromStorageKey('emerald'),
        VaultAccentPreset.emerald,
      );
      expect(
        VaultAccentPreset.fromStorageKey('unknown'),
        VaultAccentPreset.vaultBlue,
      );
      expect(
        VaultAccentPreset.fromStorageKey(null),
        VaultAccentPreset.vaultBlue,
      );
    });

    testWidgets('context.vpTokens falls back safely in bare MaterialApp',
        (tester) async {
      late VaultThemeTokens lightTokens;
      late VaultThemeTokens darkTokens;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Builder(
            builder: (ctx) {
              lightTokens = ctx.vpTokens;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('dark'),
          theme: ThemeData.dark(),
          home: Builder(
            builder: (ctx) {
              darkTokens = ctx.vpTokens;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(lightTokens.isDark, isFalse);
      expect(darkTokens.isDark, isTrue);
    });
  });

  group('SettingsNotifier accent preset persistence', () {
    test('persists and reloads accent preset via SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(const {});
      final c1 = ProviderContainer();
      addTearDown(c1.dispose);

      await c1.read(settingsProvider.notifier).setAccentPreset(
            VaultAccentPreset.emerald,
          );
      expect(c1.read(settingsProvider).accentPreset, VaultAccentPreset.emerald);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('settings_accent_preset'), 'emerald');

      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      c2.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(c2.read(settingsProvider).accentPreset, VaultAccentPreset.emerald);
    });
  });

  group('VpStyledPasswordText & PasswordStrengthMeter', () {
    test('buildSpans separates alpha, digit, and symbol colors', () {
      const alpha = Color(0xFF111111);
      const digit = Color(0xFF222222);
      const symbol = Color(0xFF333333);
      final spans = VpStyledPasswordText.buildSpans(
        'Ab12!@#x9',
        baseStyle: const TextStyle(fontSize: 14),
        alphaColor: alpha,
        digitColor: digit,
        symbolColor: symbol,
      );

      expect(spans.map((s) => s.text).toList(), ['Ab', '12', '!@#', 'x', '9']);
      expect(
        spans.map((s) => s.style?.color).toList(),
        [alpha, digit, symbol, alpha, digit],
      );
    });

    testWidgets('PasswordStrengthMeter renders 5 segments', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: Column(
              children: [
                PasswordStrengthMeter(password: '123'),
                PasswordStrengthMeter(password: 'Str0ng!Pass#2026_Vault'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 2 meters * 5 AnimatedContainer segments each = 10
      expect(find.byType(AnimatedContainer), findsNWidgets(10));
    });
  });

  group('UI acceptance regression fixes', () {
    testWidgets(
        'PopupMenuThemeData positions menus under triggers and VpDropdownBox opens below trigger',
        (tester) async {
      expect(
        AppTheme.light().popupMenuTheme.position,
        PopupMenuPosition.under,
      );
      expect(
        AppTheme.dark().popupMenuTheme.position,
        PopupMenuPosition.under,
      );

      String? selected = 'a';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (ctx, setState) => VpDropdownBox<String>(
                  value: selected!,
                  items: const [
                    DropdownMenuItem(value: 'a', child: Text('Option A')),
                    DropdownMenuItem(value: 'b', child: Text('Option B')),
                  ],
                  onChanged: (v) => setState(() => selected = v),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final triggerRect = tester.getRect(find.byType(VpDropdownBox<String>));
      await tester.tap(find.byType(VpDropdownBox<String>));
      await tester.pumpAndSettle();

      final optionBRect = tester.getRect(find.text('Option B').last);
      expect(optionBRect.top, greaterThanOrEqualTo(triggerRect.bottom - 1));

      await tester.tap(find.text('Option B').last);
      await tester.pumpAndSettle();
      expect(selected, 'b');
    });

    testWidgets(
        'SidebarNav keeps Home and category selections mutually exclusive',
        (tester) async {
      final loginSession = const VaultSessionState(
        filter: BrowseFilter(
          kind: BrowseFilterKind.category,
          category: ItemCategory.login,
        ),
      );

      bool isIndicatorActive(String label) {
        final row = find.ancestor(
          of: find.text(label),
          matching: find.byType(Row),
        );
        final indicator = tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: row.first,
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        return indicator.constraints?.maxHeight == 16 ||
            indicator.constraints?.minHeight == 16;
      }

      Widget buildSidebar({required bool isHomeSelected}) {
        return ProviderScope(
          key: ValueKey('sidebar_$isHomeSelected'),
          overrides: [
            settingsProvider.overrideWith(_LoadedSettingsNotifier.new),
            vaultSessionProvider
                .overrideWith(() => _FixedSessionNotifier(loginSession)),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 900,
                child: SidebarNav(
                  isHomeSelected: isHomeSelected,
                  onSelectHome: () {},
                  onSelectFilter: (_) {},
                  onOpenTotp: () {},
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildSidebar(isHomeSelected: false));
      await tester.pumpAndSettle();
      expect(isIndicatorActive('主页'), isFalse);
      expect(isIndicatorActive('登录'), isTrue);

      await tester.pumpWidget(buildSidebar(isHomeSelected: true));
      await tester.pumpAndSettle();
      expect(isIndicatorActive('主页'), isTrue);
      expect(isIndicatorActive('登录'), isFalse);
    });

    testWidgets(
        'SettingsScreen dialog isolates panes with RepaintBoundary and avoids outer BoxShadow wrapper',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_LoadedSettingsNotifier.new),
            vaultSessionProvider.overrideWith(
              () => _FixedSessionNotifier(const VaultSessionState()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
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

      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.elevation, 14);
      final outerDecorated = find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.ancestor(
          of: find.byWidget(material),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(outerDecorated, findsNothing);

      final rowFinder = find
          .descendant(
            of: find.byWidget(material),
            matching: find.byType(Row),
          )
          .first;
      final repaintBoundaries = find.descendant(
        of: rowFinder,
        matching: find.byType(RepaintBoundary),
      );
      expect(repaintBoundaries, findsAtLeastNWidgets(2));
    });

    testWidgets(
        'showPasswordGeneratorDialog opens compact dialog, switches modes, and closes cleanly',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_LoadedSettingsNotifier.new),
            vaultSessionProvider.overrideWith(
              () => _FixedSessionNotifier(const VaultSessionState()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () => showPasswordGeneratorDialog(ctx),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      final screenFinder = find.byType(PasswordGeneratorScreen);
      expect(screenFinder, findsOneWidget);
      expect(tester.widget<PasswordGeneratorScreen>(screenFinder).isDialog,
          isTrue);
      final size = tester.getSize(screenFinder);
      expect(size.width, lessThanOrEqualTo(540));
      expect(size.height, lessThanOrEqualTo(640));

      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      await tester.tap(find.text(zhL10n.pwdGenModePassphrase));
      await tester.pumpAndSettle();
      expect(find.text(zhL10n.pwdGenWordCountLabel), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets(
        'showPasswordGeneratorDialog in pickMode returns generated password',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? picked;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(_LoadedSettingsNotifier.new),
            vaultSessionProvider.overrideWith(
              () => _FixedSessionNotifier(const VaultSessionState()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () async {
                      picked = await showPasswordGeneratorDialog(
                        ctx,
                        pickMode: true,
                      );
                    },
                    child: const Text('Pick'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();

      final zhL10n = lookupAppLocalizations(const Locale('zh'));
      await tester.tap(find.text(zhL10n.pwdGenUseThis));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(picked, isNotNull);
      expect(picked!.length, greaterThanOrEqualTo(8));
    });
  });
}
