import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/import_export/backup_service.dart';
import 'package:vaultpass/core/models/vault_models.dart';

void main() {
  const vaultId = 'vault-test-1';

  group('VaultImportExportService CSV', () {
    test('parses exact user Enpass CSV sample (comma-separated, no header)', () {
      const sample =
          '"IBCN","用户名","飞机","电子邮箱","2262308230@qq.com","*密码","Q0SeQB2Wb9sPWc7v","网站","https://dash99.ibcn.cloud/user/edit","其他详细信息",""';

      final res = VaultImportExportService.importAuto(
        sample,
        vaultId: vaultId,
        fileExtension: 'csv',
      );

      expect(res.detectedFormat, 'Enpass CSV');
      expect(res.items.length, 1);

      final item = res.items.first;
      expect(item.title, 'IBCN');
      expect(item.primaryUsername, '飞机');
      expect(
        item.firstFieldOfType(FieldType.email)?.value,
        '2262308230@qq.com',
      );
      expect(item.primaryPassword, 'Q0SeQB2Wb9sPWc7v');
      expect(item.primaryUrl, 'https://dash99.ibcn.cloud/user/edit');
    });

    test('parses exact user Enpass sample (tab-separated, no header)', () {
      const sample =
          'IBCN\t用户名\t飞机\t电子邮箱\t2262308230@qq.com\t*密码\tQ0SeQB2Wb9sPWc7v\t网站\thttps://dash99.ibcn.cloud/user/edit\t其他详细信息\t';

      final res = VaultImportExportService.importFromCsv(
        sample,
        vaultId: vaultId,
      );

      expect(res.detectedFormat, 'Enpass TSV');
      expect(res.items.length, 1);
      final item = res.items.first;
      expect(item.title, 'IBCN');
      expect(item.primaryUsername, '飞机');
      expect(
        item.firstFieldOfType(FieldType.email)?.value,
        '2262308230@qq.com',
      );
      expect(item.primaryPassword, 'Q0SeQB2Wb9sPWc7v');
      expect(item.primaryUrl, 'https://dash99.ibcn.cloud/user/edit');
    });

    test('parses Enpass KV CSV with header, *TOTP, custom sensitive field, and trailing note',
        () {
      const csv = '''
Title,Field1,Value1,Field2,Value2
"GitHub","Username","octocat","*Password","ghp_secret123","URL","https://github.com/login","*TOTP","JBSWY3DPEHPK3PXP","*Recovery PIN","4321","Backup note"
''';

      final res = VaultImportExportService.importFromCsv(
        csv,
        vaultId: vaultId,
      );

      expect(res.detectedFormat, 'Enpass CSV');
      expect(res.items.length, 1);
      final item = res.items.first;
      expect(item.title, 'GitHub');
      expect(item.iconName, 'github');
      expect(item.primaryUsername, 'octocat');
      expect(item.primaryPassword, 'ghp_secret123');
      expect(item.primaryUrl, 'https://github.com/login');
      expect(item.primaryTotp, 'JBSWY3DPEHPK3PXP');
      expect(item.firstFieldOfType(FieldType.note)?.value, 'Backup note');
      final customPin =
          item.fields.where((f) => f.label == 'Recovery PIN').firstOrNull;
      expect(customPin, isNotNull);
      expect(customPin!.value, '4321');
      expect(customPin.isSensitive, isTrue);
    });

    test('parses UTF-8 BOM Chrome CSV and Bitwarden CSV', () {
      const chromeCsv = '\uFEFFname,url,username,password,note\n'
          'Baidu,https://passport.baidu.com,alice@qq.com,Pass123!,My Baidu\n';
      final chromeRes = VaultImportExportService.importFromCsv(
        chromeCsv,
        vaultId: vaultId,
      );
      expect(chromeRes.detectedFormat, '通用表格 CSV');
      expect(chromeRes.items.length, 1);
      expect(chromeRes.items.first.title, 'Baidu');
      expect(chromeRes.items.first.iconName, 'baidu');
      expect(chromeRes.items.first.primaryUsername, 'alice@qq.com');
      expect(
        chromeRes.items.first.firstFieldOfType(FieldType.email)?.value,
        'alice@qq.com',
      );
      expect(chromeRes.items.first.primaryPassword, 'Pass123!');

      const bwCsv =
          'folder,favorite,type,name,notes,fields,reprompt,login_uri,login_username,login_password,login_totp\n'
          '工作,1,login,GitLab,Dev server,"Token: abc-123",0,https://gitlab.com/users/sign_in,devuser,Secret99!,JBSWY3DPEHPK3PXP\n';
      final bwRes = VaultImportExportService.importFromCsv(
        bwCsv,
        vaultId: vaultId,
      );
      expect(bwRes.items.length, 1);
      final bw = bwRes.items.first;
      expect(bw.isFavorite, isTrue);
      expect(bw.tags, ['工作']);
      expect(bw.primaryTotp, 'JBSWY3DPEHPK3PXP');
      expect(
        bw.fields.any((f) => f.label == 'Token' && f.value == 'abc-123'),
        isTrue,
      );
    });

    test('exports and re-imports VaultPass CSV with BOM and extra fields', () {
      final now = DateTime.utc(2026, 5, 1);
      final items = [
        VaultItem(
          id: '1',
          vaultId: vaultId,
          category: ItemCategory.wifi,
          title: 'Home WiFi',
          fields: const [
            ItemField(
              id: 'ssid',
              label: '网络名称 (SSID)',
              value: 'MyFiber5G',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: 'Wi-Fi 密码',
              value: 'WifiPass888',
              type: FieldType.password,
              isSensitive: true,
            ),
          ],
          tags: const ['家庭'],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final csv = VaultImportExportService.exportToCsv(items, includeBom: true);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('MyFiber5G'));

      final reimported = VaultImportExportService.importFromCsv(
        csv,
        vaultId: vaultId,
      );
      expect(reimported.items.length, 1);
      expect(reimported.items.first.category, ItemCategory.wifi);
      expect(reimported.items.first.primaryPassword, 'WifiPass888');
      expect(reimported.items.first.tags, ['家庭']);
    });
  });

  group('VaultImportExportService JSON', () {
    test('round-trips VaultPass JSON and skips deleted items', () {
      final now = DateTime.utc(2026, 6, 1);
      final items = [
        VaultItem(
          id: 'a',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'Steam',
          isFavorite: true,
          tags: const ['游戏'],
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名 / 账号',
              value: 'gamer1',
              type: FieldType.text,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'SteamPwd#1',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址 (URL)',
              value: 'https://store.steampowered.com/login',
              type: FieldType.url,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        VaultItem(
          id: 'deleted',
          vaultId: vaultId,
          category: ItemCategory.secureNote,
          title: 'Deleted',
          deletedAt: now,
          fields: const [],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final jsonStr = VaultImportExportService.exportToJson(
        items,
        vaultName: '个人库',
      );
      final parsed = VaultImportExportService.importAuto(
        jsonStr,
        vaultId: vaultId,
        fileExtension: 'json',
      );
      expect(parsed.detectedFormat, 'VaultPass JSON');
      expect(parsed.items.length, 1);
      expect(parsed.items.first.title, 'Steam');
      expect(parsed.items.first.isFavorite, isTrue);
      expect(parsed.items.first.tags, ['游戏']);
      expect(parsed.items.first.id, isNot('a')); // fresh UUID assigned
    });

    test('imports Enpass JSON and Bitwarden JSON and rejects encrypted JSON', () {
      final enpassJson = jsonEncode({
        'folders': [
          {'uuid': 'f-1', 'title': '开发'}
        ],
        'items': [
          {
            'title': 'Enpass Item',
            'category': 'login',
            'favorite': 1,
            'trashed': 0,
            'folders': ['f-1'],
            'note': 'Top note',
            'fields': [
              {'type': 'username', 'label': 'Username', 'value': 'neo', 'sensitive': 0, 'deleted': 0},
              {'type': 'password', 'label': 'Password', 'value': 'Matrix#99', 'sensitive': 1, 'deleted': 0},
              {'type': 'url', 'label': 'Website', 'value': 'https://github.com/login', 'sensitive': 0, 'deleted': 0},
              {'type': 'text', 'label': 'OldField', 'value': 'stale', 'sensitive': 0, 'deleted': 1},
            ],
          },
          {
            'title': 'Trashed Item',
            'trashed': 1,
            'fields': [],
          }
        ],
      });

      final enpassRes = VaultImportExportService.importFromJson(
        enpassJson,
        vaultId: vaultId,
      );
      expect(enpassRes.detectedFormat, 'Enpass JSON');
      expect(enpassRes.items.length, 1);
      expect(enpassRes.items.first.tags, ['开发']);
      expect(enpassRes.items.first.primaryPassword, 'Matrix#99');
      expect(
        enpassRes.items.first.fields.any((f) => f.value == 'stale'),
        isFalse,
      );

      final bwJson = jsonEncode({
        'folders': [
          {'id': 'bw-f1', 'name': '财务'}
        ],
        'items': [
          {
            'type': 1,
            'name': 'PayPal',
            'folderId': 'bw-f1',
            'favorite': true,
            'notes': 'US account',
            'login': {
              'username': 'pay@example.com',
              'password': 'PaySecret#1',
              'totp': 'JBSWY3DPEHPK3PXP',
              'uris': [
                {'uri': 'https://www.paypal.com/signin'}
              ],
            },
          },
          {
            'type': 3,
            'name': 'Visa Card',
            'card': {
              'cardholderName': 'Alice',
              'number': '4111222233334444',
              'expMonth': '08',
              'expYear': '2029',
              'code': '123',
              'brand': 'Visa',
            },
          }
        ],
      });

      final bwRes = VaultImportExportService.importFromJson(
        bwJson,
        vaultId: vaultId,
      );
      expect(bwRes.detectedFormat, 'Bitwarden JSON');
      expect(bwRes.items.length, 2);
      expect(bwRes.items[0].tags, ['财务']);
      expect(bwRes.items[0].primaryTotp, 'JBSWY3DPEHPK3PXP');
      expect(bwRes.items[1].category, ItemCategory.creditCard);

      expect(
        () => VaultImportExportService.importFromJson(
          jsonEncode({'encrypted': true, 'items': []}),
          vaultId: vaultId,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VaultImportExportService.importFromJson(
          jsonEncode({'magic': 'VAULTPASS_VPX'}),
          vaultId: vaultId,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('VaultImportExportService TXT & Encoding', () {
    test('round-trips VaultPass TXT including URLs, tags, sensitive custom field, and multiline note',
        () {
      final now = DateTime.utc(2026, 7, 1);
      final items = [
        VaultItem(
          id: 't-1',
          vaultId: vaultId,
          category: ItemCategory.login,
          title: 'IBCN',
          isFavorite: true,
          tags: const ['云服务', '常用'],
          fields: const [
            ItemField(
              id: 'username',
              label: '用户名 / 账号',
              value: '飞机',
              type: FieldType.text,
            ),
            ItemField(
              id: 'email',
              label: '邮箱',
              value: '2262308230@qq.com',
              type: FieldType.email,
            ),
            ItemField(
              id: 'password',
              label: '密码',
              value: 'Q0SeQB2Wb9sPWc7v',
              type: FieldType.password,
              isSensitive: true,
            ),
            ItemField(
              id: 'url',
              label: '网址 (URL)',
              value: 'https://dash99.ibcn.cloud/user/edit',
              type: FieldType.url,
            ),
            ItemField(
              id: 'custom_pin',
              label: '安全 PIN',
              value: '9527',
              type: FieldType.password,
              isSensitive: true,
              isCustom: true,
            ),
            ItemField(
              id: 'note',
              label: '备注',
              value: '第一行备注\n第二行备注',
              type: FieldType.note,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ];

      final txt = VaultImportExportService.exportToTxt(
        items,
        vaultName: '主保险库',
      );
      final res = VaultImportExportService.importAuto(
        txt,
        vaultId: vaultId,
        fileExtension: 'txt',
      );

      expect(res.detectedFormat, '结构化 TXT');
      expect(res.items.length, 1);
      final parsed = res.items.first;
      expect(parsed.title, 'IBCN');
      expect(parsed.isFavorite, isTrue);
      expect(parsed.tags, containsAll(['云服务', '常用']));
      expect(parsed.primaryUsername, '飞机');
      expect(parsed.primaryPassword, 'Q0SeQB2Wb9sPWc7v');
      expect(parsed.primaryUrl, 'https://dash99.ibcn.cloud/user/edit');
      expect(
        parsed.firstFieldOfType(FieldType.note)?.value,
        '第一行备注\n第二行备注',
      );
      final pinField =
          parsed.fields.where((f) => f.label == '安全 PIN').firstOrNull;
      expect(pinField, isNotNull);
      expect(pinField!.value, '9527');
      expect(pinField.isSensitive, isTrue);
    });

    test('imports Enpass TXT and TSV-inside-TXT fallback', () {
      const enpassTxt = '''
IBCN
用户名 : 飞机
电子邮箱 : 2262308230@qq.com
*密码 : Q0SeQB2Wb9sPWc7v
网站 : https://dash99.ibcn.cloud/user/edit

GitHub
用户名 : dev
密码 : gh_password
网站 : https://github.com/login
''';

      final res = VaultImportExportService.importFromTxt(
        enpassTxt,
        vaultId: vaultId,
      );
      expect(res.detectedFormat, '结构化 TXT');
      expect(res.items.length, 2);
      expect(res.items[0].title, 'IBCN');
      expect(res.items[0].primaryPassword, 'Q0SeQB2Wb9sPWc7v');
      expect(res.items[1].title, 'GitHub');
      expect(res.items[1].iconName, 'github');

      const tsvInTxt =
          'IBCN\t用户名\t飞机\t电子邮箱\t2262308230@qq.com\t*密码\tQ0SeQB2Wb9sPWc7v\t网站\thttps://dash99.ibcn.cloud/user/edit\t其他详细信息\t';
      final fallbackRes = VaultImportExportService.importAuto(
        tsvInTxt,
        vaultId: vaultId,
        fileExtension: 'txt',
      );
      expect(fallbackRes.items.length, 1);
      expect(fallbackRes.items.first.title, 'IBCN');
      expect(fallbackRes.items.first.primaryPassword, 'Q0SeQB2Wb9sPWc7v');
    });

    test('decodes UTF-8 BOM and UTF-16 LE BOM byte sequences cleanly', () {
      const text = 'IBCN,用户名,飞机';
      final utf8Bom = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
      expect(VaultImportExportService.decodeTextBytes(utf8Bom), text);

      final utf16LeBytes = <int>[0xFF, 0xFE];
      for (final cu in text.codeUnits) {
        utf16LeBytes.add(cu & 0xFF);
        utf16LeBytes.add((cu >> 8) & 0xFF);
      }
      expect(
        VaultImportExportService.decodeTextBytes(Uint8List.fromList(utf16LeBytes)),
        text,
      );
    });

    test('handles TXT bare title after blank line, colons and dashes in notes, unrelated CSV, malformed JSON, and deduplicated Chrome email',
        () {
      // 1. TXT bare title after leading blank line + multiline note with colons & dashes
      final now = DateTime.utc(2026, 8, 1);
      final noteItem = VaultItem(
        id: 'n-1',
        vaultId: vaultId,
        category: ItemCategory.login,
        title: 'Meeting Portal',
        fields: const [
          ItemField(
            id: 'username',
            label: '用户名 / 账号',
            value: 'alice',
            type: FieldType.text,
          ),
          ItemField(
            id: 'password',
            label: '密码',
            value: 'Secret#123',
            type: FieldType.password,
            isSensitive: true,
          ),
          ItemField(
            id: 'note',
            label: '备注',
            value: '10:30 开会\n说明: 测试内容\n--------\n第二段备注',
            type: FieldType.note,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final exportedTxt = VaultImportExportService.exportToTxt([noteItem]);
      final reimportedTxt = VaultImportExportService.importFromTxt(
        exportedTxt,
        vaultId: vaultId,
      );
      expect(reimportedTxt.items.length, 1);
      expect(
        reimportedTxt.items.first.firstFieldOfType(FieldType.note)?.value,
        '10:30 开会\n说明: 测试内容\n--------\n第二段备注',
      );

      // Leading blank line before bare Enpass TXT title
      const blankLeadTxt = '\n\nMyService\n用户名 : bob\n密码 : Pass999\n';
      final leadRes = VaultImportExportService.importFromTxt(
        blankLeadTxt,
        vaultId: vaultId,
      );
      expect(leadRes.items.length, 1);
      expect(leadRes.items.first.title, 'MyService');
      expect(leadRes.items.first.primaryUsername, 'bob');

      // 2. Unrelated non-password CSV should return 0 items cleanly
      const unrelatedCsv = 'Product,Price,Qty\nApple,5.5,10\nBanana,3.2,20\n';
      final unrelatedRes = VaultImportExportService.importFromCsv(
        unrelatedCsv,
        vaultId: vaultId,
      );
      expect(unrelatedRes.items, isEmpty);

      // 3. Malformed VaultPass JSON entry should be skipped without throwing
      final malformedJson = jsonEncode({
        'format': 'vaultpass_json',
        'items': [
          {'title': 12345, 'fields': 'invalid_not_a_list'},
          noteItem.toJson(),
        ],
      });
      final jsonRes = VaultImportExportService.importFromJson(
        malformedJson,
        vaultId: vaultId,
      );
      expect(jsonRes.items.length, 1);
      expect(jsonRes.skippedCount, 1);

      // 4. Chrome CSV email deduplication: email goes to email field, username field stays empty
      const chromeCsv = 'name,url,username,password\nSite,https://example.com,user@example.com,Pwd123!\n';
      final chromeRes = VaultImportExportService.importFromCsv(
        chromeCsv,
        vaultId: vaultId,
      );
      expect(chromeRes.items.length, 1);
      final cItem = chromeRes.items.first;
      expect(cItem.firstFieldOfType(FieldType.email)?.value, 'user@example.com');
      expect(cItem.fields.where((f) => f.id == 'username').first.value, isEmpty);
      expect(cItem.primaryUsername, 'user@example.com');
    });
  });
}
