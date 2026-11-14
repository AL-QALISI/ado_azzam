// =====================================================================
// الترجمة: assets/lang/ar.json و assets/lang/en.json (نفس فكرة lang/*.json في زاجل سوفت).
// • كل نص في الواجهة له مفتاح ثابت (مثل "cart.title") في الملفين معاً — اختبار
//   test/i18n_keys_test.dart يفشل إن اختلفت المفاتيح أو استُعمل مفتاح غير موجود.
// • t('key')                ← نص الواجهة باللغة الحالية (يسقط للعربية ثم للمفتاح).
// • t('key', {'n': 3})      ← مع متغيرات {n} داخل النص.
// • pick(name, nameEn)      ← بيانات المتجر (name/name_en من الخادم) حسب اللغة.
// =====================================================================
import 'dart:convert';
import 'dart:ui' show Locale, TextDirection;

import 'package:flutter/services.dart' show rootBundle;

class StringsBundle {
  final Map<String, String> ar;
  final Map<String, String> en;
  const StringsBundle({required this.ar, required this.en});

  static Map<String, String> parse(String json) {
    final m = jsonDecode(json) as Map<String, dynamic>;
    return {for (final e in m.entries) e.key: '${e.value}'};
  }

  static Future<StringsBundle> load() async => StringsBundle(
        ar: parse(await rootBundle.loadString('assets/lang/ar.json')),
        en: parse(await rootBundle.loadString('assets/lang/en.json')),
      );
}

const List<String> kSupportedLangs = ['ar', 'en'];

class Tr {
  final String code; // ar | en
  final StringsBundle bundle;
  const Tr(this.code, this.bundle);

  bool get isAr => code == 'ar';
  TextDirection get dir => isAr ? TextDirection.rtl : TextDirection.ltr;
  Locale get locale => Locale(code);

  String t(String key, [Map<String, Object?>? params]) {
    var s = (isAr ? bundle.ar[key] : bundle.en[key]) ?? bundle.ar[key] ?? key;
    params?.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
    return s;
  }

  /// بيانات المتجر: بالعربية العربي، وبالإنجليزية name_en إن وُجد وإلا العربي
  String pick(String ar, String? en) => (!isAr && en != null && en.trim().isNotEmpty) ? en : ar;
}
