import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/diagnostics/diagnostic_log_service.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/settings_screen.dart';
import 'package:vaultpass/ui/widgets/diagnostic_log_dialog.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  _TestSettingsNotifier(this._initial);
  final AppSettingsState _initial;

  @override
  AppSettingsState build() => _initial;

  @override
  Future<void> setDiagnosticLoggingEnabled(bool enabled) async {
    state = state.copyWith(diagnosticLoggingEnabled: enabled);
    await DiagnosticLogService.instance.setEnabled(enabled);
  }
}

class _IdleSessionNotifier extends VaultSessionNotifier {
  @override
  VaultSessionState build() =>
      const VaultSessionState(phase: VaultScreenPhase.locked);
}

Future<void> _pumpUntilLoaded(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('vp_diag_test_');
    await DiagnosticLogService.instance.resetForTesting();
    AppDiagnostics.resetForTesting();
    DiagnosticLogService.instance.setDirectoryProviderForTesting(() => tempDir);
  });

  tearDown(() async {
    await DiagnosticLogService.instance.resetForTesting();
    AppDiagnostics.resetForTesting();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('DiagnosticLogService', () {
    test('does not write files when disabled, and persists + rotates when enabled',
        () async {
      AppDiagnostics.record('boot', 'before enable');
      await DiagnosticLogService.instance.flushForTesting();
      final logFile =
          File('${tempDir.path}${Platform.pathSeparator}vaultpass.log');
      expect(await logFile.exists(), isFalse);

      DiagnosticLogService.instance.setMaxFileBytesForTesting(500);
      await DiagnosticLogService.instance.setEnabled(true);

      expect(await logFile.exists(), isTrue);
      expect(await logFile.readAsString(), contains('before enable'));

      for (var i = 0; i < 6; i++) {
        AppDiagnostics.record(
          'sync.test',
          'event number $i from https://secret.example.com user alice@example.com '
              r'at C:\Users\alice\VaultPass\vault.db',
        );
      }
      await DiagnosticLogService.instance.flushForTesting();

      final prevFile =
          File('${tempDir.path}${Platform.pathSeparator}vaultpass.prev.log');
      expect(await prevFile.exists(), isTrue);

      final combined = await DiagnosticLogService.instance.readCombinedLogs();
      expect(combined, contains('event number 5'));
      expect(combined, contains('[REDACTED_URL]'));
      expect(combined, contains('[REDACTED_EMAIL]'));
      expect(combined, contains('[REDACTED_USER]'));
      expect(combined, isNot(contains('secret.example.com')));
      expect(combined, isNot(contains('alice@example.com')));
      expect(combined, isNot(contains(r'Users\alice')));

      await DiagnosticLogService.instance.clearLogs();
      expect(await logFile.exists(), isFalse);
      expect(await prevFile.exists(), isFalse);
      expect(AppDiagnostics.entries, isEmpty);
    });

    test('sanitizes externally imported log files', () {
      const raw = '''
[ERROR] Failed login for bob@corp.com at https://internal.corp/api
C:\\Users\\bob\\AppData\\VaultPass\\data.db password=TopSecretValue123
/Users/bob/Library/Application Support/VaultPass
''';
      final sanitized =
          DiagnosticLogService.instance.sanitizeExternalLogContent(raw);
      expect(sanitized, contains('[REDACTED_EMAIL]'));
      expect(sanitized, contains('[REDACTED_URL]'));
      expect(sanitized, contains('[REDACTED_USER]'));
      expect(sanitized, contains('[REDACTED_SECRET]'));
      expect(sanitized, isNot(contains('bob@corp.com')));
      expect(sanitized, isNot(contains('TopSecretValue123')));
      expect(sanitized, isNot(contains('internal.corp')));
    });

    test('builds GitHub issue URL within 3600 chars even with huge logs', () {
      final hugeLogs = List.generate(
        200,
        (i) => '[2026-12-12T00:00:${(i % 60).toString().padLeft(2, '0')}Z] '
            '[WARN] [webdav.sync] Sync attempt #$i failed with timeout',
      ).join('\n');

      final payload = DiagnosticLogService.instance.buildGitHubFeedbackPayload(
        title: 'Sync timeout issue',
        description: 'Fails on large vault sync.',
        isBug: true,
        includeLogs: true,
        combinedLogs: hugeLogs,
      );

      final url = payload.issueUri.toString();
      expect(
        url,
        startsWith('https://github.com/s1150574460-hue/VaultPass/issues/new'),
      );
      expect(url.length, lessThanOrEqualTo(3600));
      expect(payload.logsTruncatedForUrl, isTrue);
      expect(payload.fullMarkdownBody, contains('Sync attempt #0'));
      expect(payload.fullMarkdownBody, contains('Sync attempt #199'));
    });

    test('buildGitHubFeedbackPayload redacts raw secrets passed directly', () {
      const raw =
          'Error for bob@corp.org at https://vault.internal/api '
          '{"password":"RawLeakPassword123"} C:/Users/bob/vault.db';
      final payload = DiagnosticLogService.instance.buildGitHubFeedbackPayload(
        title: 'Bug',
        description: 'Details',
        isBug: true,
        includeLogs: true,
        combinedLogs: raw,
      );
      expect(payload.fullMarkdownBody, isNot(contains('bob@corp.org')));
      expect(payload.fullMarkdownBody, isNot(contains('vault.internal')));
      expect(payload.fullMarkdownBody, isNot(contains('RawLeakPassword123')));
      expect(payload.fullMarkdownBody, isNot(contains('Users/bob')));
      expect(payload.fullMarkdownBody, contains('[REDACTED_EMAIL]'));
      expect(payload.fullMarkdownBody, contains('[REDACTED_URL]'));
      expect(payload.fullMarkdownBody, contains('[REDACTED_SECRET]'));
      expect(payload.fullMarkdownBody, contains('[REDACTED_USER]'));
    });

    test('SettingsNotifier persists diagnosticLoggingEnabled', () async {
      SharedPreferences.setMockInitialValues({
        'settings_diagnostic_logging_enabled': true,
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(settingsProvider);
      for (var i = 0; i < 20; i++) {
        if (container.read(settingsProvider).loaded) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(container.read(settingsProvider).diagnosticLoggingEnabled, isTrue);
      expect(DiagnosticLogService.instance.isEnabled, isTrue);

      await container
          .read(settingsProvider.notifier)
          .setDiagnosticLoggingEnabled(false);
      expect(
        container.read(settingsProvider).diagnosticLoggingEnabled,
        isFalse,
      );
      expect(DiagnosticLogService.instance.isEnabled, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('settings_diagnostic_logging_enabled'), isFalse);
    });
  });

  group('Settings & GitHub feedback UI', () {
    testWidgets(
        'Settings Appearance section toggles logging, opens log viewer, and submits GitHub feedback',
        timeout: const Timeout(Duration(seconds: 10)),
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const windowsChannel = MethodChannel('com.vaultpass.app/windows_native');
      final launchedUrls = <String>[];
      String? copiedClipboard;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        if (call.method == 'launchExternalUrl') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          launchedUrls.add(args['url'] as String);
          return true;
        }
        return null;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          copiedClipboard = args['text'] as String?;
          return null;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(windowsChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final settingsNotifier = _TestSettingsNotifier(
        AppSettingsState(loaded: true, diagnosticLoggingEnabled: false),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(() => settingsNotifier),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
          ],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SettingsScreen(isDialog: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('外观与关于'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('一键提交 GitHub 问题反馈'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      // Toggle diagnostic logging on
      final toggleRow = find.ancestor(
        of: find.text('启用本地诊断日志'),
        matching: find.byType(Row),
      );
      final toggleSwitch = find.descendant(
        of: toggleRow.first,
        matching: find.byType(Switch),
      );
      await tester.tap(toggleSwitch);
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(settingsNotifier.state.diagnosticLoggingEnabled, isTrue);
      expect(DiagnosticLogService.instance.isEnabled, isTrue);

      // Open Log Viewer
      await tester.tap(find.text('查看与导出诊断日志'));
      await _pumpUntilLoaded(tester);
      expect(find.text('日志记录已开启'), findsOneWidget);
      expect(find.text('提交到 GitHub 反馈'), findsOneWidget);

      // Transition to GitHub Feedback Dialog
      await tester.tap(find.text('提交到 GitHub 反馈'));
      await _pumpUntilLoaded(tester);
      expect(find.text('提交 GitHub 问题反馈'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, '反馈标题（可选）'),
        'Test issue from widget test',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('一键导入并打开 GitHub'));
      await tester.tap(find.text('一键导入并打开 GitHub'));
      await tester.pumpAndSettle();

      expect(copiedClipboard, contains('诊断日志（已脱敏）'));
      if (Platform.isWindows) {
        expect(launchedUrls.length, 1);
        expect(
          launchedUrls.single,
          startsWith(
            'https://github.com/s1150574460-hue/VaultPass/issues/new',
          ),
        );
        expect(
          launchedUrls.single,
          contains('Test+issue+from+widget+test'),
        );
      }
    });

    testWidgets(
        'Diagnostic log viewer and GitHub feedback dialogs render cleanly on 360x640 mobile viewport',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settingsNotifier = _TestSettingsNotifier(
        AppSettingsState(loaded: true, diagnosticLoggingEnabled: true),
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
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () =>
                          showDiagnosticLogViewerDialog(context, ref),
                      child: const Text('OpenViewer'),
                    ),
                    ElevatedButton(
                      onPressed: () => showGitHubFeedbackDialog(context, ref),
                      child: const Text('OpenFeedback'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenViewer'));
      await _pumpUntilLoaded(tester);
      expect(find.text('诊断日志'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('关闭设置'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenFeedback'));
      await _pumpUntilLoaded(tester);
      expect(find.text('提交 GitHub 问题反馈'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
