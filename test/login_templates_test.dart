import 'package:flutter_test/flutter_test.dart';
import 'package:vaultpass/core/models/login_templates.dart';

void main() {
  group('LoginTemplates catalog', () {
    test('contains unique IDs and valid HTTPS URLs', () {
      final ids = <String>{};
      for (final tpl in LoginTemplates.all) {
        expect(ids.add(tpl.id), isTrue, reason: 'Duplicate id: ${tpl.id}');
        expect(tpl.name.trim(), isNotEmpty);
        final uri = Uri.tryParse(tpl.url);
        expect(uri, isNotNull, reason: 'Invalid URL for ${tpl.id}');
        expect(uri!.scheme, 'https', reason: 'Expected https for ${tpl.id}');
        expect(uri.host, isNotEmpty);
      }
      expect(LoginTemplates.all.length, greaterThanOrEqualTo(60));
    });

    test('includes all user-requested popular sites', () {
      const expectedIds = [
        'google',
        'facebook',
        'apple',
        'x',
        'taobao',
        'baidu',
        'ubisoft',
        'steam',
        'alipay',
        'youtube',
      ];
      for (final id in expectedIds) {
        expect(
          LoginTemplates.byId(id),
          isNotNull,
          reason: 'Missing requested template: $id',
        );
      }
    });

    test('supports searching by Chinese, English, pinyin, and domain', () {
      expect(
        LoginTemplates.search(query: '谷歌').map((e) => e.id),
        contains('google'),
      );
      expect(
        LoginTemplates.search(query: '育碧').map((e) => e.id),
        contains('ubisoft'),
      );
      expect(
        LoginTemplates.search(query: 'zhifubao').map((e) => e.id),
        contains('alipay'),
      );
      expect(
        LoginTemplates.search(query: 'twitter').map((e) => e.id),
        contains('x'),
      );
      expect(
        LoginTemplates.search(query: 'taobao.com').map((e) => e.id),
        contains('taobao'),
      );
      expect(
        LoginTemplates.search(query: 'Steam').map((e) => e.id),
        contains('steam'),
      );
      expect(
        LoginTemplates.search(popularOnly: true).every((e) => e.isPopular),
        isTrue,
      );
      expect(
        LoginTemplates.search(group: LoginTemplateGroup.gaming)
            .every((e) => e.group == LoginTemplateGroup.gaming),
        isTrue,
      );
    });
  });
}
