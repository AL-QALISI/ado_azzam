// يفشل إن اختلفت مفاتيح ملفي الترجمة، أو استُعمل في الكود مفتاح غير موجود، أو بقيت قيمة فارغة.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _read(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final ar = _read('assets/lang/ar.json');
  final en = _read('assets/lang/en.json');

  test('ar.json و en.json لهما المفاتيح نفسها', () {
    final onlyAr = ar.keys.toSet().difference(en.keys.toSet());
    final onlyEn = en.keys.toSet().difference(ar.keys.toSet());
    expect(onlyAr, isEmpty, reason: 'مفاتيح في ar.json فقط: $onlyAr');
    expect(onlyEn, isEmpty, reason: 'مفاتيح في en.json فقط: $onlyEn');
  });

  test('لا قيم فارغة، والإنجليزية بلا حروف عربية', () {
    for (final k in ar.keys) {
      expect('${ar[k]}'.trim(), isNotEmpty, reason: 'ar.$k فارغ');
      expect('${en[k]}'.trim(), isNotEmpty, reason: 'en.$k فارغ');
      expect(RegExp(r'[؀-ۿ]').hasMatch('${en[k]}'), isFalse, reason: 'en.$k فيه عربي: ${en[k]}');
    }
  });

  test('المتغيرات {x} نفسها في اللغتين', () {
    final re = RegExp(r'\{(\w+)\}');
    for (final k in ar.keys) {
      final a = re.allMatches('${ar[k]}').map((m) => m[1]).toSet();
      final e = re.allMatches('${en[k]}').map((m) => m[1]).toSet();
      expect(a, e, reason: 'متغيرات $k مختلفة');
    }
  });

  test('كل مفتاح مستعمل في lib/ موجود في الملفين', () {
    final used = <String>{};
    final re = RegExp(r"\bt\('([a-z0-9_]+\.[a-z0-9_.]+)'");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in re.allMatches(f.readAsStringSync())) {
        used.add(m[1]!);
      }
    }
    // المفاتيح المركّبة ديناميكياً: sort.$s و status.$s و channel.$s و loc.*
    used.addAll([
      for (final s in ['newest', 'price_asc', 'price_desc', 'best', 'rating']) 'sort.$s',
      for (final s in ['new', 'processing', 'shipped', 'delivered', 'cancelled']) 'status.$s',
      for (final s in ['app', 'whatsapp', 'site']) 'channel.$s',
      for (final s in ['service_off', 'denied', 'denied_forever', 'error']) 'loc.$s',
    ]);
    final missing = used.where((k) => !ar.containsKey(k)).toList()..sort();
    expect(missing, isEmpty, reason: 'مفاتيح مستعملة وغير مترجمة: $missing');
    expect(used.length, greaterThan(150));
  });
}
