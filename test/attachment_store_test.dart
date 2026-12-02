import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/crypto/vault_crypto.dart';
import 'package:vaultpass/core/models/vault_models.dart';
import 'package:vaultpass/core/storage/attachment_store.dart';
import 'package:vaultpass/core/storage/vault_repository.dart';

class _MemKeyStore extends BiometricKeyStore {
  @override
  Future<void> deleteDek(String vaultId) async {}

  @override
  Future<void> deletePinEnvelope(String vaultId) async {}

  @override
  Future<void> deleteWebDavConfig(String vaultId) async {}
}

void main() {
  group('AttachmentStore 64KB chunked AES-256-GCM', () {
    test('multi-chunk (>200 KB), exact 64KB, and 0-byte round-trips without plaintext leak',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_att_round_');
      try {
        final store = AttachmentStore(rootDirProvider: () async => tmp);
        final dek = VaultCrypto.generateRandomBytes(32);

        // 1. >200 KB file with repeated recognizable plaintext marker
        final marker = utf8.encode('PASSPORT_SECRET_MARKER_2026_');
        final bigBytes = Uint8List(210 * 1024);
        for (var i = 0; i < bigBytes.length; i++) {
          bigBytes[i] = marker[i % marker.length];
        }
        final srcFile = File('${tmp.path}${Platform.pathSeparator}passport.png');
        await srcFile.writeAsBytes(bigBytes);

        final meta = await store.encryptFile(
          vaultId: 'vault-1',
          itemId: 'item-1',
          sourceFile: srcFile,
          dek: dek,
        );
        expect(meta.chunkSize, AttachmentStore.defaultChunkSize);
        expect(meta.chunkCount, 4);
        expect(meta.sizeBytes, bigBytes.length);
        expect(meta.mimeType, 'image/png');

        final vpaFile = await store.attachmentFile('vault-1', meta.id);
        final diskBytes = await vpaFile.readAsBytes();
        final diskStr = String.fromCharCodes(diskBytes);
        expect(diskStr.startsWith('VPATT001'), isTrue);
        expect(diskStr.contains('PASSPORT_SECRET_MARKER_2026_'), isFalse);

        final destFile = File('${tmp.path}${Platform.pathSeparator}out.png');
        await store.decryptToFile(
          vaultId: 'vault-1',
          itemId: 'item-1',
          attachment: meta,
          dek: dek,
          destinationFile: destFile,
        );
        expect(await destFile.readAsBytes(), equals(bigBytes));

        final inMemory = await store.decryptToBytes(
          vaultId: 'vault-1',
          itemId: 'item-1',
          attachment: meta,
          dek: dek,
        );
        expect(inMemory, equals(bigBytes));

        // 2. Exact 64KB boundary
        final exact64 = Uint8List.fromList(
          List<int>.generate(65536, (i) => (i * 7) & 0xFF),
        );
        final meta64 = await store.encryptBytes(
          vaultId: 'vault-1',
          itemId: 'item-1',
          bytes: exact64,
          fileName: 'ssh_id_ed25519.key',
          dek: dek,
        );
        expect(meta64.chunkCount, 1);
        expect(
          await store.decryptToBytes(
            vaultId: 'vault-1',
            itemId: 'item-1',
            attachment: meta64,
            dek: dek,
          ),
          equals(exact64),
        );

        // 3. 0-byte empty file
        final metaEmpty = await store.encryptBytes(
          vaultId: 'vault-1',
          itemId: 'item-1',
          bytes: Uint8List(0),
          fileName: 'empty.txt',
          dek: dek,
        );
        expect(metaEmpty.chunkCount, 1);
        expect(metaEmpty.sizeBytes, 0);
        expect(
          await store.decryptToBytes(
            vaultId: 'vault-1',
            itemId: 'item-1',
            attachment: metaEmpty,
            dek: dek,
          ),
          isEmpty,
        );

        VaultCrypto.zeroize(dek);
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('detects bit flips, chunk swaps, truncation, trailing bytes, and wrong context',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_att_tamper_');
      try {
        final store = AttachmentStore(rootDirProvider: () async => tmp);
        final dek = VaultCrypto.generateRandomBytes(32);
        final wrongDek = VaultCrypto.generateRandomBytes(32);

        // 140 KB -> 3 chunks (64KB, 64KB, 12KB)
        final plain = Uint8List.fromList(
          List<int>.generate(140 * 1024, (i) => (i * 13 + 5) & 0xFF),
        );
        final meta = await store.encryptBytes(
          vaultId: 'vault-sec',
          itemId: 'item-sec',
          bytes: plain,
          fileName: 'recovery.pem',
          dek: dek,
        );
        expect(meta.chunkCount, 3);

        // Wrong vaultId, itemId, or DEK
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-other',
            itemId: 'item-sec',
            attachment: meta,
            dek: dek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-sec',
            itemId: 'item-other',
            attachment: meta,
            dek: dek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-sec',
            itemId: 'item-sec',
            attachment: meta,
            dek: wrongDek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );

        final vpaFile = await store.attachmentFile('vault-sec', meta.id);
        final origBytes = await vpaFile.readAsBytes();

        // 1. Append unauthenticated trailing bytes
        final withTrailing = Uint8List.fromList([...origBytes, 0x99]);
        await vpaFile.writeAsBytes(withTrailing);
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-sec',
            itemId: 'item-sec',
            attachment: meta,
            dek: dek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );

        // 2. Truncated final chunk
        await vpaFile.writeAsBytes(origBytes.sublist(0, origBytes.length - 5));
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-sec',
            itemId: 'item-sec',
            attachment: meta,
            dek: dek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );

        // 3. Bit flip inside first chunk ciphertext
        final flipped = Uint8List.fromList(origBytes);
        flipped[flipped.length - 40] ^= 0x01;
        await vpaFile.writeAsBytes(flipped);
        final failedOut = File('${tmp.path}${Platform.pathSeparator}fail.pem');
        await expectLater(
          () => store.decryptToFile(
            vaultId: 'vault-sec',
            itemId: 'item-sec',
            attachment: meta,
            dek: dek,
            destinationFile: failedOut,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        expect(await failedOut.exists(), isFalse);

        // 4. Swap Chunk 0 and Chunk 1 (both 64KB) -> AAD chunkIndex mismatch must fail!
        final headerLen =
            ByteData.sublistView(origBytes, 8, 12).getUint32(0, Endian.big);
        final chunk0Start = 12 + headerLen;
        final chunkRecordSize = 4 + 12 + AttachmentStore.defaultChunkSize + 16;
        final chunk1Start = chunk0Start + chunkRecordSize;
        final swapped = Uint8List.fromList(origBytes);
        final c0 = origBytes.sublist(chunk0Start, chunk1Start);
        final c1 = origBytes.sublist(chunk1Start, chunk1Start + chunkRecordSize);
        swapped.setRange(chunk0Start, chunk1Start, c1);
        swapped.setRange(chunk1Start, chunk1Start + chunkRecordSize, c0);
        await vpaFile.writeAsBytes(swapped);
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-sec',
            itemId: 'item-sec',
            attachment: meta,
            dek: dek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );

        VaultCrypto.zeroize(dek);
        VaultCrypto.zeroize(wrongDek);
      } finally {
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('SQLCipher persists attachments and VaultRepository.deleteVault cleans .vpa files',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_att_repo_');
      final repo = VaultRepository(
        keyStore: _MemKeyStore(),
        rootDirProvider: () async => tmp,
      );
      try {
        final created = await repo.createVault(
          name: 'Attachment Vault',
          masterPassword: 'AttMaster#2026',
        );
        final secretBytes = Uint8List.fromList(utf8.encode('-----BEGIN OPENSSH PRIVATE KEY-----'));
        final attMeta = await repo.attachmentStore.encryptBytes(
          vaultId: created.summary.id,
          itemId: 'ssh-1',
          bytes: secretBytes,
          fileName: 'id_ed25519',
          dek: created.dek,
        );

        final now = DateTime.utc(2026, 11, 30, 18, 0);
        final item = VaultItem(
          id: 'ssh-1',
          vaultId: created.summary.id,
          category: ItemCategory.computer,
          title: 'Prod Bastion',
          fields: const [],
          attachments: [attMeta],
          createdAt: now,
          updatedAt: now,
        );
        await repo.saveItem(
          created.copyWith(data: created.data.copyWith(items: [item], updatedAt: now)),
          item,
        );

        repo.closeVaultStore(created.summary.id);
        final reopened =
            await repo.unlockWithPassword(created.summary, 'AttMaster#2026');
        expect(reopened.data.items.single.attachments.length, 1);
        expect(
          await repo.attachmentStore.hasAttachment(created.summary.id, attMeta.id),
          isTrue,
        );

        await repo.deleteVault(created.summary.id);
        expect(
          await repo.attachmentStore.hasAttachment(created.summary.id, attMeta.id),
          isFalse,
        );
        VaultCrypto.zeroize(created.dek);
        VaultCrypto.zeroize(reopened.dek);
      } finally {
        repo.closeAllStores();
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });

    test('reEncryptAttachment streams across vaults/items without plaintext temp files and enforces new AAD',
        () async {
      final tmp = await Directory.systemTemp.createTemp('vp_att_reenc_');
      final store = AttachmentStore(rootDirProvider: () async => tmp);
      final srcDek = VaultCrypto.generateRandomBytes(32);
      final dstDek = VaultCrypto.generateRandomBytes(32);
      final plain = Uint8List.fromList(
        List<int>.generate(140 * 1024, (i) => (i * 19 + 5) & 0xFF),
      );
      try {
        final srcMeta = await store.encryptBytes(
          vaultId: 'vault-a',
          itemId: 'item-1',
          bytes: plain,
          fileName: 'backup_key.pem',
          dek: srcDek,
        );

        final dstMeta = await store.reEncryptAttachment(
          sourceVaultId: 'vault-a',
          sourceItemId: 'item-1',
          sourceAttachment: srcMeta,
          sourceDek: srcDek,
          targetVaultId: 'vault-b',
          targetItemId: 'item-2',
          targetDek: dstDek,
        );

        expect(dstMeta.id, isNot(srcMeta.id));
        expect(dstMeta.sha256Hex, srcMeta.sha256Hex);
        expect(dstMeta.sizeBytes, srcMeta.sizeBytes);

        final decrypted = await store.decryptToBytes(
          vaultId: 'vault-b',
          itemId: 'item-2',
          attachment: dstMeta,
          dek: dstDek,
        );
        expect(decrypted, plain);

        // Rejects source DEK or mismatched item/vault on target attachment
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-b',
            itemId: 'item-2',
            attachment: dstMeta,
            dek: srcDek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );
        await expectLater(
          () => store.decryptToBytes(
            vaultId: 'vault-b',
            itemId: 'item-1',
            attachment: dstMeta,
            dek: dstDek,
          ),
          throwsA(isA<VaultDecryptionException>()),
        );

        final tmpFiles = await tmp
            .list(recursive: true)
            .where((e) => e.path.endsWith('.tmp'))
            .toList();
        expect(tmpFiles, isEmpty);
      } finally {
        VaultCrypto.zeroize(srcDek);
        VaultCrypto.zeroize(dstDek);
        if (await tmp.exists()) {
          await tmp.delete(recursive: true);
        }
      }
    });
  });
}
