import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/sqlcipher_vault_store.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';

class _MemKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

void main() {
  group('SqlcipherVaultStore & VaultRepository migration', () {
    test('encrypts sqlite db on disk, supports FTS5 + CJK search, rejects wrong DEK',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_sqlcipher_');
      try {
        final dbPath = '${tmp.path}${Platform.pathSeparator}test.db';
        final dek = VaultCrypto.generateRandomBytes(32);
        final wrongDek = VaultCrypto.generateRandomBytes(32);

        final now = DateTime.utc(2026, 11, 30, 12, 0);
        final item1 = VaultItem(
          id: 'item-1',
          vaultId: 'v1',
          category: ItemCategory.login,
          title: 'GitHub Main Account',
          subtitle: 'alice@example.com',
          tags: const ['dev', '工作'],
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名',
              value: 'alice_octo',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'SuperSecret_Plaintext_ShouldNeverAppear_123!',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
        final item2 = VaultItem(
          id: 'item-2',
          vaultId: 'v1',
          category: ItemCategory.bankAccount,
          title: '招商银行工资卡',
          tags: const ['财务'],
          fields: const [
            ItemField(
              id: 'bank_name',
              label: '银行名称',
              value: 'CMB China',
              type: FieldType.text,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );

        final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        store.replaceAllItems(
          VaultData(
            vaultId: 'v1',
            items: [item1, item2],
            updatedAt: now,
          ),
        );
        expect(store.searchItemIds('github'), {'item-1'});
        expect(store.searchItemIds('alice@example.com'), {'item-1'});
        expect(store.searchItemIds('招行'), isEmpty);
        expect(store.searchItemIds('招商'), {'item-2'});
        expect(store.searchItemIds('SuperSecret_Plaintext'), isEmpty);
        store.close();

        final rawBytes = await File(dbPath).readAsBytes();
        final rawLatin1 = String.fromCharCodes(rawBytes);
        expect(rawLatin1.startsWith('SQLite format 3'), isFalse);
        expect(rawLatin1.contains('GitHub Main Account'), isFalse);
        expect(rawLatin1.contains('SuperSecret_Plaintext'), isFalse);

        expect(
          () => SqlcipherVaultStore.open(dbPath: dbPath, dek: wrongDek),
          throwsA(isA<VaultDecryptionException>()),
        );

        final reopened = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        final loaded = reopened.loadVaultData(vaultId: 'v1');
        expect(loaded.items.length, 2);
        expect(
          loaded.items.firstWhere((i) => i.id == 'item-1').primaryPassword,
          'SuperSecret_Plaintext_ShouldNeverAppear_123!',
        );
        reopened.close();
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test(
        'VaultRepository incremental CRUD, header-only password change, and .vph tamper guard',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_repo_sqlc_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmp,
      );
      try {
        final created = await repo.createVault(
          name: 'Primary SQLCipher',
          masterPassword: 'OldPassword#2026',
        );
        expect(created.summary.storageEngine, 'sqlcipher');
        expect(created.summary.filePath.endsWith('.db'), isTrue);

        final now = DateTime.utc(2026, 11, 30, 14, 0);
        final i1 = VaultItem(
          id: 'i1',
          vaultId: created.summary.id,
          category: ItemCategory.login,
          title: 'Cloudflare',
          fields: const [
            ItemField(
              id: 'u',
              label: '账号',
              value: 'ops@example.org',
              type: FieldType.email,
            ),
            ItemField(
              id: 'p',
              label: '密码',
              value: 'CfSecret!99',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
        final i2 = i1.copyWith(id: 'i2', title: '支付宝企业版');

        final vAfterSave = created.copyWith(
          data: created.data.copyWith(items: [i1], updatedAt: now),
        );
        await repo.saveItem(vAfterSave, i1);
        await repo.saveItemsBatch(
          vAfterSave.copyWith(
            data: vAfterSave.data.copyWith(items: [i2, i1], updatedAt: now),
          ),
          [i2],
        );

        expect(
          repo.searchItemIdsAcrossVaults([created.summary.id], '支付'),
          {'i2'},
        );
        expect(
          repo.searchItemIdsAcrossVaults([created.summary.id], 'cloud'),
          {'i1'},
        );

        await repo.deleteItemPermanently(vAfterSave, 'i1');
        expect(
          repo.searchItemIdsAcrossVaults([created.summary.id], 'cloud'),
          isEmpty,
        );

        // Header-only master password rotation preserves all items
        final rotated = await repo.changeMasterPassword(
          vault: vAfterSave.copyWith(
            data: vAfterSave.data.copyWith(items: [i2], updatedAt: now),
          ),
          currentPassword: 'OldPassword#2026',
          newPassword: 'NewPassword#2026',
        );
        repo.closeVaultStore(created.summary.id);

        await expectLater(
          () => repo.unlockWithPassword(rotated.summary, 'OldPassword#2026'),
          throwsA(isA<VaultDecryptionException>()),
        );

        final unlockedNew =
            await repo.unlockWithPassword(rotated.summary, 'NewPassword#2026');
        expect(unlockedNew.data.items.map((e) => e.id), ['i2']);
        repo.closeVaultStore(created.summary.id);

        // Tamper .vph KDF iterations -> must reject via DEK or password
        final vphPath = rotated.summary.filePath
            .replaceFirst(RegExp(r'\.db$'), '.vph');
        final vphMap =
            jsonDecode(await File(vphPath).readAsString()) as Map<String, dynamic>;
        ((vphMap['header'] as Map<String, dynamic>)['kdfParams']
            as Map<String, dynamic>)['iterations'] = 1;
        await File(vphPath).writeAsString(jsonEncode(vphMap));

        await expectLater(
          () => repo.unlockWithResolvedDek(
            rotated.summary,
            Uint8List.fromList(unlockedNew.dek),
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        VaultCrypto.zeroize(unlockedNew.dek);
      } finally {
        repo.closeAllStores();
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test(
        'rejects legacy local .vpx storage engine while importing/re-exporting v2 .vpx encrypted backups cleanly',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_migrate_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmp,
      );
      try {
        final vaultsDir =
            Directory('${tmp.path}${Platform.pathSeparator}vaults');
        await vaultsDir.create(recursive: true);

        const vaultId = 'legacy-vault-001';
        final keys = await VaultCrypto.createNewVaultKeys(
          vaultId: vaultId,
          vaultName: 'Backup Vault',
          masterPassword: 'LegacyPwd#2026',
          useIsolate: false,
          memoryKiB: 4096,
          iterations: 1,
        );
        final now = DateTime.utc(2026, 11, 20, 8, 30);
        final backupItems = [
          VaultItem(
            id: 'leg-1',
            vaultId: vaultId,
            category: ItemCategory.login,
            title: 'Backup Entry',
            fields: const [
              ItemField(
                id: 'password',
                label: '密码',
                value: 'LegacySecret!888',
                type: FieldType.password,
                isSensitive: true,
              ),
            ],
            createdAt: now,
            updatedAt: now,
          ),
        ];
        final backupData = VaultData(
          vaultId: vaultId,
          items: backupItems,
          updatedAt: now,
        );
        final vpxEnvelope = await VaultCrypto.encryptVaultContainer(
          data: backupData,
          header: keys.header,
          dek: keys.dek,
        );
        final vpxFile = File(
          '${vaultsDir.path}${Platform.pathSeparator}$vaultId.vpx',
        );
        await vpxFile.writeAsString(vpxEnvelope);

        final legacySummary = VaultSummary(
          id: vaultId,
          name: 'Legacy Vault',
          filePath: vpxFile.path,
          storageEngine: 'vpx',
          createdAt: now,
        );
        await expectLater(
          () => repo.unlockWithPassword(legacySummary, 'LegacyPwd#2026'),
          throwsA(isA<VaultDecryptionException>()),
        );

        // v2 .vpx encrypted backup import creates a SQLCipher + .vph vault cleanly.
        final imported = await repo.importEncryptedBackup(
          envelopeJson: vpxEnvelope,
          masterPassword: 'LegacyPwd#2026',
          overrideName: 'Imported Backup',
        );
        expect(imported.summary.storageEngine, 'sqlcipher');
        expect(imported.summary.filePath.endsWith('.db'), isTrue);
        expect(imported.summary.name, 'Imported Backup');
        expect(imported.data.items.length, 1);
        expect(imported.data.items.single.primaryPassword, 'LegacySecret!888');

        // Listed summary points to SQLCipher now
        final listed = await repo.listVaults();
        expect(listed.single.storageEngine, 'sqlcipher');
        expect(listed.single.filePath, imported.summary.filePath);

        // Re-export valid .vpx snapshot from imported vault
        final reExported = await VaultCrypto.encryptVaultContainer(
          data: imported.data,
          header: imported.header,
          dek: imported.dek,
        );
        final roundTrip = await VaultCrypto.decryptVaultContainer(
          reExported,
          masterPassword: 'LegacyPwd#2026',
          useIsolate: false,
        );
        expect(roundTrip.data.items.single.id, 'leg-1');
        expect(roundTrip.data.items.single.primaryPassword, 'LegacySecret!888');

        VaultCrypto.zeroize(keys.dek);
        VaultCrypto.zeroize(imported.dek);
        VaultCrypto.zeroize(roundTrip.dek);
      } finally {
        repo.closeAllStores();
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test(
        'opens legacy formatVersion 1 SQLCipher .vph/.db vaults, auto-upgrades to v2 on password unlock, and blocks v2->v1 downgrade tampering',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_v1_sqlcipher_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmp,
      );
      try {
        final vaultsDir =
            Directory('${tmp.path}${Platform.pathSeparator}vaults');
        await vaultsDir.create(recursive: true);

        const vaultId = 'sqlcipher-v1-header';
        final kdfParams = VaultCrypto.createDefaultKdfParams(
          memoryKiB: 4096,
          iterations: 1,
        );
        final kek = await VaultCrypto.deriveKek(
          'LegacyPwd#2026',
          kdfParams,
          useIsolate: false,
        );
        final dek = VaultCrypto.generateRandomBytes(32);
        final legacyWrappedDek = await VaultCrypto.encryptAesGcm(
          dek,
          kek,
          aad: Uint8List.fromList(utf8.encode('dek:$vaultId')),
        );
        VaultCrypto.zeroize(kek);

        final now = DateTime.utc(2026, 12, 1, 14, 9);
        final v1Header = VaultHeader(
          formatVersion: 1,
          vaultId: vaultId,
          vaultName: '个人保险库',
          kdfParams: kdfParams,
          wrappedDek: legacyWrappedDek,
          updatedAt: now,
        );
        final v1AadHash =
            await SqlcipherVaultStore.computeHeaderAadSha256(v1Header);

        final dbPath = '${vaultsDir.path}${Platform.pathSeparator}$vaultId.db';
        final vphPath =
            '${vaultsDir.path}${Platform.pathSeparator}$vaultId.vph';
        final store = SqlcipherVaultStore.open(dbPath: dbPath, dek: dek);
        final item = VaultItem(
          id: 'item-1',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'GitHub',
          fields: const [
            ItemField(
              id: 'pwd',
              label: '密码',
              value: 'Secr3t!Pass',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
        store.replaceAllItems(
          VaultData(vaultId: vaultId, items: [item], updatedAt: now),
          headerAadSha256: v1AadHash,
        );
        store.close();

        await File(vphPath).writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'magic': 'VAULTPASS_VPH',
            'storageEngine': 'sqlcipher',
            'header': v1Header.toJson(),
          }),
        );
        final summary = VaultSummary(
          id: vaultId,
          name: '个人保险库',
          filePath: dbPath,
          storageEngine: 'sqlcipher',
          createdAt: now,
        );
        await File(
          '${vaultsDir.path}${Platform.pathSeparator}vaults_index.json',
        ).writeAsString(jsonEncode([summary.toJson()]));

        // 1. Unlocking via cached DEK (PIN/biometric path) succeeds and preserves v1 .vph.
        final unlockedByDek = await repo.unlockWithResolvedDek(
          summary,
          Uint8List.fromList(dek),
        );
        expect(unlockedByDek.header.formatVersion, 1);
        expect(unlockedByDek.data.items.single.primaryPassword, 'Secr3t!Pass');
        VaultCrypto.zeroize(unlockedByDek.dek);
        repo.closeVaultStore(vaultId);

        // 2. Unlocking via master password succeeds and auto-upgrades .vph + DB AAD to v2.
        final unlockedByPwd =
            await repo.unlockWithPassword(summary, 'LegacyPwd#2026');
        expect(unlockedByPwd.header.formatVersion, 2);
        expect(unlockedByPwd.data.items.single.primaryPassword, 'Secr3t!Pass');
        VaultCrypto.zeroize(unlockedByPwd.dek);
        repo.closeVaultStore(vaultId);

        final vphJson =
            jsonDecode(await File(vphPath).readAsString()) as Map<String, dynamic>;
        expect(
          (vphJson['header'] as Map<String, dynamic>)['formatVersion'],
          VaultHeader.currentFormatVersion,
        );

        // 3. Subsequent password & DEK unlocks both work cleanly on the upgraded v2 vault.
        final reUnlockedPwd =
            await repo.unlockWithPassword(summary, 'LegacyPwd#2026');
        expect(reUnlockedPwd.header.formatVersion, 2);
        VaultCrypto.zeroize(reUnlockedPwd.dek);
        repo.closeVaultStore(vaultId);

        final reUnlockedDek = await repo.unlockWithResolvedDek(
          summary,
          Uint8List.fromList(dek),
        );
        expect(reUnlockedDek.header.formatVersion, 2);
        VaultCrypto.zeroize(reUnlockedDek.dek);
        repo.closeVaultStore(vaultId);

        // 4. Tampering the upgraded .vph back to formatVersion 1 must be rejected.
        (vphJson['header'] as Map<String, dynamic>)['formatVersion'] = 1;
        await File(vphPath).writeAsString(jsonEncode(vphJson));
        await expectLater(
          () => repo.unlockWithPassword(summary, 'LegacyPwd#2026'),
          throwsA(isA<VaultDecryptionException>()),
        );
        await expectLater(
          () => repo.unlockWithResolvedDek(summary, Uint8List.fromList(dek)),
          throwsA(isA<VaultDecryptionException>()),
        );

        VaultCrypto.zeroize(dek);
      } finally {
        repo.closeAllStores();
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test(
        'upgrades legacy formatVersion 1 .vpx encrypted backup to v2 on importEncryptedBackup while preserving vaultId',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_v1_import_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmp,
      );
      try {
        const vaultId = 'legacy-backup-v1';
        final kdfParams = VaultCrypto.createDefaultKdfParams(
          memoryKiB: 4096,
          iterations: 1,
        );
        final kek = await VaultCrypto.deriveKek(
          'BackupPwd#2026',
          kdfParams,
          useIsolate: false,
        );
        final dek = VaultCrypto.generateRandomBytes(32);
        final legacyWrappedDek = await VaultCrypto.encryptAesGcm(
          dek,
          kek,
          aad: Uint8List.fromList(utf8.encode('dek:$vaultId')),
        );
        VaultCrypto.zeroize(kek);

        final now = DateTime.utc(2026, 11, 28, 10, 0);
        final v1Header = VaultHeader(
          formatVersion: 1,
          vaultId: vaultId,
          vaultName: 'V1 Backup',
          kdfParams: kdfParams,
          wrappedDek: legacyWrappedDek,
          updatedAt: now,
        );
        final v1Data = VaultData(
          vaultId: vaultId,
          items: [
            VaultItem(
              id: 'b-1',
              vaultId: vaultId,
              category: ItemCategory.login,
              title: 'Mail',
              fields: const [
                ItemField(
                  id: 'p1',
                  label: '密码',
                  value: 'MailPass#99',
                  type: FieldType.password,
                  isSensitive: true,
                ),
              ],
              createdAt: now,
              updatedAt: now,
            ),
          ],
          updatedAt: now,
        );
        final v1Envelope = await VaultCrypto.encryptVaultContainer(
          data: v1Data,
          header: v1Header,
          dek: dek,
        );
        VaultCrypto.zeroize(dek);

        final imported = await repo.importEncryptedBackup(
          envelopeJson: v1Envelope,
          masterPassword: 'BackupPwd#2026',
          preserveVaultId: true,
        );
        expect(imported.summary.id, vaultId);
        expect(imported.header.formatVersion, VaultHeader.currentFormatVersion);
        expect(imported.data.items.single.primaryPassword, 'MailPass#99');
        VaultCrypto.zeroize(imported.dek);
        repo.closeVaultStore(vaultId);

        final unlocked =
            await repo.unlockWithPassword(imported.summary, 'BackupPwd#2026');
        expect(unlocked.header.formatVersion, VaultHeader.currentFormatVersion);
        expect(unlocked.data.items.single.primaryPassword, 'MailPass#99');
        VaultCrypto.zeroize(unlocked.dek);
      } finally {
        repo.closeAllStores();
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });
}
