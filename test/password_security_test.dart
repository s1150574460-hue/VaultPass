import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/security/breach_check_service.dart';
import 'package:vaultpass/core/security/eff_wordlist.dart';
import 'package:vaultpass/core/security/password_audit.dart';
import 'package:vaultpass/core/security/password_generator.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';
import 'package:vaultpass/core/sync/webdav_sync_service.dart';
import 'package:vaultpass/ui/screens/item_editor_screen.dart';

class _InMemoryKeyStore extends BiometricKeyStore {
  final Map<String, Uint8List> deks = {};
  final Map<String, WebDavConfig> davs = {};

  @override
  Future<void> saveDek(String vaultId, Uint8List dek) async {
    deks[vaultId] = Uint8List.fromList(dek);
  }

  @override
  Future<Uint8List?> readDek(String vaultId) async => deks[vaultId];

  @override
  Future<void> deleteDek(String vaultId) async {
    deks.remove(vaultId);
  }

  @override
  Future<void> deletePinEnvelope(String vaultId) async {}

  @override
  Future<void> saveWebDavConfig(String vaultId, WebDavConfig config) async {
    davs[vaultId] = config;
  }

  @override
  Future<WebDavConfig?> readWebDavConfig(String vaultId) async => davs[vaultId];

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {
    davs.remove(vaultId);
  }
}

void main() {
  group('PasswordGenerator & PasswordAuditService', () {
    test('generated random passwords satisfy length and character classes', () {
      final pwd = PasswordGenerator.generateRandom(
        const PasswordGeneratorOptions(
          length: 20,
          includeUppercase: true,
          includeLowercase: true,
          includeDigits: true,
          includeSymbols: true,
          excludeAmbiguous: true,
        ),
      );
      expect(pwd.length, 20);
      expect(RegExp(r'[A-Z]').hasMatch(pwd), isTrue);
      expect(RegExp(r'[a-z]').hasMatch(pwd), isTrue);
      expect(RegExp(r'[0-9]').hasMatch(pwd), isTrue);
      expect(RegExp(r'[^a-zA-Z0-9]').hasMatch(pwd), isTrue);
      expect(RegExp(r'[0O1lI]').hasMatch(pwd), isFalse);
    });

    test('passphrase generator produces requested words', () {
      final phrase = PasswordGenerator.generatePassphrase(
        const PassphraseOptions(
          wordCount: 5,
          separator: '-',
          capitalize: true,
          includeNumber: true,
        ),
      );
      final parts = phrase.split('-');
      expect(parts.length, 5);
      expect(RegExp(r'\d').hasMatch(phrase), isTrue);
    });

    test('audit identifies weak, reused, old, and missing 2FA items', () {
      final now = DateTime.utc(2026, 11, 25);
      final oldDate = now.subtract(const Duration(days: 220));
      final items = [
        VaultItem(
          id: '1',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Weak Site',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: '123456',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: oldDate,
          updatedAt: oldDate,
        ),
        VaultItem(
          id: '2',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Reuse A',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'SharedStr0ng!Pass#1',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 't',
              label: 'TOTP',
              value: 'JBSWY3DPEHPK3PXP',
              type: FieldType.totp,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: '3',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Reuse B',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'SharedStr0ng!Pass#1',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final report = PasswordAuditService.analyze(items, now: now);
      expect(report.totalChecked, 3);
      expect(report.weakItems.map((e) => e.id), contains('1'));
      expect(report.reusedGroups.length, 1);
      expect(report.reusedCount, 2);
      expect(report.oldItems.map((e) => e.id), contains('1'));
      expect(report.missing2faItems.map((e) => e.id), containsAll(['1', '3']));
      expect(report.healthScore, lessThan(80));
    });

    test('expanded categories preserve legacy IDs and provide field templates',
        () {
      expect(ItemCategory.values.length, 12);
      for (final legacyId in [
        'login',
        'creditCard',
        'bankAccount',
        'identity',
        'secureNote',
        'license',
        'wifi',
        'passport',
      ]) {
        expect(ItemCategory.fromId(legacyId).id, legacyId);
      }
      for (final cat in ItemCategory.values) {
        expect(
          ItemTemplates.defaultFieldsFor(cat),
          isNotEmpty,
          reason: 'Expected template fields for ${cat.id}',
        );
      }
    });

    test('audit detects strong items, similar passwords, and breach penalties',
        () {
      final now = DateTime.utc(2026, 11, 25);
      final items = [
        VaultItem(
          id: 'strong-1',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Strong',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'K9#mQx!7Lp2@Vr8z',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 't',
              label: 'TOTP',
              value: 'JBSWY3DPEHPK3PXP',
              type: FieldType.totp,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: 'sim-1',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Sim A',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'SecurePass2025!',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: 'sim-2',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Sim B',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'SecurePass2026!',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final cleanReport = PasswordAuditService.analyze(items, now: now);
      expect(cleanReport.strongItems.map((e) => e.id), ['strong-1']);
      expect(
        cleanReport.similarItems.map((e) => e.id),
        containsAll(['sim-1', 'sim-2']),
      );

      final breachedReport = PasswordAuditService.analyze(
        items,
        now: now,
        breachedItemIds: {'strong-1'},
      );
      expect(breachedReport.strongItems, isEmpty);
      expect(breachedReport.healthScore, lessThan(cleanReport.healthScore));
    });

    test('BreachCheckService uses k-anonymity 5-char SHA-1 prefix only',
        () async {
      // SHA-1("password") = 5BAA61E4C9B93F3F0682250B6CF8331B7EE68FD8
      Uri? requestedUri;
      final mockClient = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          '00000000000000000000000000000000000:1\n'
          '1E4C9B93F3F0682250B6CF8331B7EE68FD8:12345\n',
          200,
        );
      });

      final service = BreachCheckService(client: mockClient);
      final now = DateTime.utc(2026, 11, 25);
      final results = await service.checkItems([
        VaultItem(
          id: 'pwned-1',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Old Site',
          fields: const [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'password',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      expect(
        requestedUri.toString(),
        'https://api.pwnedpasswords.com/range/5BAA6',
      );
      expect(results, {'pwned-1': 12345});
    });

    test('penalizes keyboard walks, weak roots with years, and sequential patterns',
        () {
      for (final weak in [
        'Qwerty2026!',
        'Admin@2025',
        '1qaz2wsx!',
        'Abcd1234!',
      ]) {
        final report = PasswordGenerator.evaluateStrength(weak);
        expect(
          report.level.score,
          lessThanOrEqualTo(1),
          reason: '$weak should be classified as weak/veryWeak',
        );
      }

      final strong = PasswordGenerator.evaluateStrength('K9#mQx!7Lp2@Vr8z');
      expect(strong.level, PasswordStrengthLevel.veryStrong);
    });

    test('BreachCheckService concurrent pool reports progress and supports cancellation',
        () async {
      final now = DateTime.utc(2026, 11, 25);
      final items = List.generate(
        10,
        (i) => VaultItem(
          id: 'item-$i',
          vaultId: 'v',
          category: ItemCategory.login,
          title: 'Site $i',
          fields: [
            ItemField(
              id: 'p',
              label: '密码',
              value: 'UniquePass_$i!#9x',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final seenProgress = <(int, int)>[];
      final mockClient = MockClient((req) async {
        // Trigger match for item-0 only ("UniquePass_0!#9x")
        final sha = await BreachCheckService.sha1HexUpper('UniquePass_0!#9x');
        if (req.url.path.endsWith('/${sha.substring(0, 5)}')) {
          return http.Response('${sha.substring(5)}:42\n', 200);
        }
        return http.Response('AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA:0\n', 200);
      });

      final service = BreachCheckService(client: mockClient);
      final results = await service.checkItems(
        items,
        concurrency: 4,
        onProgress: (done, total) => seenProgress.add((done, total)),
      );

      expect(results, {'item-0': 42});
      expect(seenProgress.first, (0, 10));
      expect(seenProgress.last, (10, 10));

      // Verify cancellation stops processing immediately
      var cancelled = false;
      var callCount = 0;
      final cancelClient = MockClient((req) async {
        callCount++;
        cancelled = true;
        return http.Response('', 200);
      });
      final cancelService = BreachCheckService(client: cancelClient);
      final cancelRes = await cancelService.checkItems(
        items,
        concurrency: 1,
        isCancelled: () => cancelled,
      );
      expect(cancelRes, isEmpty);
      expect(callCount, 1);
    });

    test('VaultRepository renames and deletes vaults cleanly including backup files',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('vaultpass_mv_test_');
      final ks = _InMemoryKeyStore();
      final repo = VaultRepository(
        keyStore: ks,
        rootDirProvider: () async => tmpDir,
      );
      try {
        final created = await repo.createVault(
          name: 'Original',
          masterPassword: 'VaultRename#2026',
          enableBiometric: true,
        );
        final bakFile = File('${created.summary.filePath}.bak');
        await bakFile.writeAsString('stale-backup');

        final renamed = await repo.renameVault(created, 'Renamed Work');
        expect(renamed.summary.name, 'Renamed Work');
        expect(renamed.header.vaultName, 'Renamed Work');
        final listed = await repo.listVaults();
        expect(listed.single.name, 'Renamed Work');

        await repo.deleteVault(renamed.summary.id);
        expect(await File(renamed.summary.filePath).exists(), isFalse);
        expect(await bakFile.exists(), isFalse);
        expect(await ks.readDek(renamed.summary.id), isNull);
        expect(await repo.listVaults(), isEmpty);
        VaultCrypto.zeroize(renamed.dek);
      } finally {
        repo.closeAllStores();
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('ItemEditorScreen.parseTags splits commas and semicolons cleanly', () {
      expect(
        ItemEditorScreen.parseTags('work, dev; finance；个人，常用; work'),
        ['work', 'dev', 'finance', '个人', '常用'],
      );
    });

    test('EFF Diceware wordlist has 7,776 unique entries and powers passphrases',
        () {
      expect(EffWordlist.words.length, 7776);
      expect(EffWordlist.words.toSet().length, 7776);
      expect(PasswordGenerator.passphraseWordlistSize, 7776);

      final phrase = PasswordGenerator.generatePassphrase(
        const PassphraseOptions(
          wordCount: 6,
          separator: '-',
          capitalize: false,
          includeNumber: false,
        ),
      );
      final parts = phrase.split('-');
      expect(parts.length, 6);
      for (final w in parts) {
        expect(EffWordlist.words.contains(w), isTrue);
      }
    });

    test('native zxcvbn evaluates patterns, contextual userInputs, and Dart fallback',
        () {
      expect(VaultCrypto.isNativeCryptoActive, isTrue);

      final weak = PasswordGenerator.evaluateStrength('123456');
      expect(weak.usedZxcvbn, isTrue);
      expect(weak.level, PasswordStrengthLevel.veryWeak);
      expect(weak.warning, isNotNull);

      final phrase = PasswordGenerator.evaluateStrength(
        'correct-horse-battery-staple',
      );
      expect(phrase.usedZxcvbn, isTrue);
      expect(phrase.level, PasswordStrengthLevel.veryStrong);

      final noCtx = PasswordGenerator.evaluateStrength('VaultPass2026!');
      final withCtx = PasswordGenerator.evaluateStrength(
        'VaultPass2026!',
        userInputs: ['VaultPass', 'alice@example.com'],
      );
      expect(withCtx.guessesLog10!, lessThan(noCtx.guessesLog10!));
      expect(withCtx.level.score, lessThanOrEqualTo(2));

      // Verify Dart fallback still evaluates cleanly when native engine disabled
      VaultCrypto.preferNativeBackend = false;
      try {
        final fallback = PasswordGenerator.evaluateStrength('Qwerty2026!');
        expect(fallback.usedZxcvbn, isFalse);
        expect(fallback.level.score, lessThanOrEqualTo(1));
      } finally {
        VaultCrypto.preferNativeBackend = true;
      }
    });
  });
}
