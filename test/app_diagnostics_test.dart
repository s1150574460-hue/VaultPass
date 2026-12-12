import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/diagnostics/app_diagnostics.dart';

void main() {
  tearDown(() {
    AppDiagnostics.resetForTesting();
  });

  group('AppDiagnostics', () {
    test('evicts oldest entries when ring buffer reaches capacity', () {
      AppDiagnostics.setCapacityForTesting(3);

      for (var i = 1; i <= 5; i++) {
        AppDiagnostics.record('test.tag', 'event $i');
      }

      final entries = AppDiagnostics.entries;
      expect(entries.length, 3);
      expect(entries.map((e) => e.message).toList(), [
        'event 3',
        'event 4',
        'event 5',
      ]);
      expect(AppDiagnostics.countByTag('test.tag'), 3);
    });

    test('redacts OTP URIs, URLs, auth headers, secret KV pairs, and long tokens',
        () {
      const secretPass = 'MyUltraSecretPass99';
      const secretDek = '0123456789abcdef0123456789abcdef0123456789abcdef';
      const otpSecret = 'JBSWY3DPEHPK3PXP';

      AppDiagnostics.record(
        'security.test',
        'Failed otpauth://totp/Example:alice?secret=$otpSecret&issuer=Example '
            'from https://vault.example.com/dav/secret-path?foo=bar '
            'auth Bearer dGhpcy1pcy1hLXNlY3JldC10b2tlbg==',
        error: StateError(
          'password=$secretPass dek=$secretDek raw=$secretDek',
        ),
        level: AppDiagnosticLevel.error,
      );

      final exported = AppDiagnostics.exportText();
      expect(exported, contains('[REDACTED_OTP]'));
      expect(exported, contains('[REDACTED_URL]'));
      expect(exported, contains('[REDACTED_AUTH]'));
      expect(exported, contains('[REDACTED_SECRET]'));
      expect(exported, contains('[REDACTED_TOKEN]'));
      expect(exported, isNot(contains(secretPass)));
      expect(exported, isNot(contains(secretDek)));
      expect(exported, isNot(contains(otpSecret)));
      expect(exported, isNot(contains('vault.example.com')));
      expect(exported, isNot(contains('dGhpcy1pcy1hLXNlY3JldC10b2tlbg')));
    });

    test('truncates overly long detail strings with ellipsis', () {
      final longMsg = List.filled(400, 'a ').join();
      final sanitized = AppDiagnostics.sanitize(longMsg);
      expect(sanitized.length, lessThanOrEqualTo(AppDiagnostics.maxDetailLength));
      expect(sanitized, endsWith('...'));
    });

    test('returns unmodifiable snapshot and exports empty marker when cleared', () {
      AppDiagnostics.record('a', 'msg');
      final snapshot = AppDiagnostics.entries;
      expect(() => snapshot.clear(), throwsUnsupportedError);

      AppDiagnostics.clear();
      expect(AppDiagnostics.entries, isEmpty);
      expect(AppDiagnostics.exportText(), 'VaultPass Diagnostics: (empty)');
    });

    test('redacts JSON-quoted secrets and forward-slash Windows user paths', () {
      const sample =
          '{"password":"JsonSecret99","private_key":"priv_abc_123"} '
          'file=C:/Users/alice/VaultPass/vault.db';
      final redacted = AppDiagnostics.redactSecrets(sample);
      expect(redacted, isNot(contains('JsonSecret99')));
      expect(redacted, isNot(contains('priv_abc_123')));
      expect(redacted, isNot(contains('Users/alice')));
      expect(redacted, contains('[REDACTED_SECRET]'));
      expect(redacted, contains('C:/Users/[REDACTED_USER]/VaultPass/vault.db'));
    });
  });
}
