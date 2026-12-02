import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/platform/windows_clipboard.dart';
import 'package:vaultpass/core/platform/windows_idle_monitor.dart';

void main() {
  group('Windows platform security helpers', () {
    test('WindowsClipboard writes text with privacy flags and clears only matching value',
        () async {
      if (!Platform.isWindows) return;

      const secret = 'VP_TestSecret#2026';
      final ok = await WindowsClipboard.setSensitiveText(secret);
      expect(ok, isTrue);

      expect(await WindowsClipboard.readText(), secret);
      expect(
        await WindowsClipboard.hasFormat(WindowsClipboard.fmtCanIncludeHistory),
        isTrue,
      );
      expect(
        await WindowsClipboard.hasFormat(WindowsClipboard.fmtCanUploadCloud),
        isTrue,
      );
      expect(
        await WindowsClipboard.hasFormat(WindowsClipboard.fmtExcludeMonitor),
        isTrue,
      );

      // Should NOT clear if expected does not match current clipboard
      final clearedMismatch =
          await WindowsClipboard.clearIfMatches('SomeOtherValue');
      expect(clearedMismatch, isFalse);
      expect(await WindowsClipboard.readText(), secret);

      // Should clear when matching exact secret
      final clearedMatch = await WindowsClipboard.clearIfMatches(secret);
      expect(clearedMatch, isTrue);
      expect(await WindowsClipboard.readText(), isNull);
    });

    test('WindowsIdleMonitor returns non-negative system idle duration', () {
      if (!Platform.isWindows) return;
      final duration = WindowsIdleMonitor.getSystemIdleDuration();
      expect(duration, isNotNull);
      expect(duration!.isNegative, isFalse);
    });
  });
}
