// ملفا البيئة env/dev.json و env/prod.json (لـ --dart-define-from-file): صيغتهما صحيحة ومفاتيحهما كما يقرؤها app_config.dart.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _read(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  for (final name in ['dev', 'prod']) {
    test('env/$name.json: JSON صالح بالمفتاحين API_ORIGIN و SITE_KEY نصّين، والأصل رابط http(s) بلا مسار', () {
      final j = _read('env/$name.json');
      expect(j.keys.toSet(), {'API_ORIGIN', 'SITE_KEY'});
      expect(j['API_ORIGIN'], isA<String>());
      expect(j['SITE_KEY'], isA<String>());
      final u = Uri.parse(j['API_ORIGIN'] as String);
      expect(u.scheme, anyOf('http', 'https'));
      expect(u.host, isNotEmpty);
      expect(u.path, anyOf('', '/'));
      final key = j['SITE_KEY'] as String;
      // فارغ ⇒ التطبيق يعرض رسالة «غير مربوط» الحالية (AppConfig.isConfigured = false)
      if (key.isNotEmpty) expect(key, startsWith('zs_'));
    });
  }

  test('الإصدار عبر https فقط (نسخة الإصدار لا تسمح بـ http)', () {
    expect(Uri.parse(_read('env/prod.json')['API_ORIGIN'] as String).scheme, 'https');
  });
}
