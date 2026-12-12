import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';
import 'package:vaultpass/core/ipc/browser_extension_registrar.dart';
import 'package:vaultpass/core/platform/platform_bridge.dart';
import 'package:vaultpass/state/app_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const windowsChannel = MethodChannel('com.vaultpass.app/windows_native');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(windowsChannel, null);
    AppDiagnostics.resetForTesting();
  });

  group('R2 Batch D, F & G explicit error handling', () {
    test('DEF-041/043/044: PlatformBridge logs PlatformException and preserves fallbacks',
        skip: !Platform.isWindows
            ? 'Windows-only PlatformBridge channel test'
            : null,
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        throw PlatformException(code: 'WIN_ERR', message: 'simulated failure');
      });

      await PlatformBridge.setFlagSecure(true);
      await PlatformBridge.sendWindowsIpcMessage(1, '{"ok":true}');
      await PlatformBridge.deleteHardwareKey('v-1');
      expect(await PlatformBridge.getWindowsLaunchAtStartup(), isNull);
      expect(await PlatformBridge.setWindowsLaunchAtStartup(true), isFalse);

      expect(AppDiagnostics.countByTag('platform.flag_secure'), 1);
      expect(AppDiagnostics.countByTag('platform.ipc'), 1);
      expect(AppDiagnostics.countByTag('platform.hardware_key'), 1);
      expect(AppDiagnostics.countByTag('platform.autostart'), 2);
    });

    test('DEF-042: getHardwareKeyCapability distinguishes MissingPlugin vs PlatformException',
        skip: !Platform.isWindows
            ? 'Windows-only PlatformBridge channel test'
            : null,
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, null);

      final missingCap = await PlatformBridge.getHardwareKeyCapability();
      expect(missingCap.supported, isFalse);
      expect(missingCap.backing, 'none');
      expect(AppDiagnostics.countByTag('platform.hardware_key'), 1);

      AppDiagnostics.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        throw PlatformException(code: 'TPM_ERR', message: 'TPM query failed');
      });

      await expectLater(
        PlatformBridge.getHardwareKeyCapability,
        throwsA(isA<HardwareKeyException>()),
      );
      expect(AppDiagnostics.countByTag('platform.hardware_key'), 1);
    });

    test('DEF-048: BrowserExtensionRegistrar parses valid IDs cleanly', () {
      final ids = BrowserExtensionRegistrar.parseChromeExtensionIds(
        'abcdefghijklmnopabcdefghijklmnop, invalid_id ; aaaaaaaaaaaaaaaabbbbbbbbbbbbbbbb',
      );
      expect(ids.length, 2);
    });

    test('DEF-077: createAdditionalVault returns explicit error string on failure',
        () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final tmp = await Directory.systemTemp.createTemp('vp_r2_dfg_');
      // Create a regular file where the vaults directory is expected to force createVault IO failure.
      final blockingFile = File('${tmp.path}${Platform.pathSeparator}vaults');
      await blockingFile.writeAsString('not-a-dir');

      const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathChannel, (call) async => tmp.path);
      try {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final notifier = container.read(vaultSessionProvider.notifier);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final err = await notifier.createAdditionalVault(
          name: 'Work',
          masterPassword: 'StrongPassword#2026',
        );
        expect(err, isNotNull);
        expect(err, contains('新增保险库失败'));
        expect(AppDiagnostics.countByTag('session.create_vault'), 1);
      } finally {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathChannel, null);
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });
}
