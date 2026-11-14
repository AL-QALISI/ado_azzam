// تنسيق العرض فقط (لا حساب): المبالغ كما أرسلها الخادم، مع العملة من إعدادات المتجر.
import '../i18n/strings.dart';

String money(num v, String currency) {
  final s = v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
  final grouped = _group(s);
  final c = currency.trim();
  return c.isEmpty ? grouped : '$grouped $c';
}

String _group(String s) {
  final parts = s.split('.');
  var intPart = parts[0];
  final neg = intPart.startsWith('-');
  if (neg) intPart = intPart.substring(1);
  final b = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) b.write(',');
    b.write(intPart[i]);
  }
  return '${neg ? '-' : ''}$b${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// رمز العملة كما كتبه صاحب المتجر؛ وبالإنجليزية نعرض الرمز الدولي للرموز العربية الشائعة
const Map<String, String> _currencyEn = {
  'ر.س': 'SAR',
  'ر.ي': 'YER',
  'ريال': 'SAR',
  'ريال يمني': 'YER',
  'د.إ': 'AED',
  'د.ك': 'KWD',
  'ر.ق': 'QAR',
  'ر.ع': 'OMR',
  'د.ب': 'BHD',
  'ج.م': 'EGP',
  'د.أ': 'JOD',
};

String currencyLabel(String lang, String currency) {
  final c = currency.trim();
  if (lang == 'ar') return c;
  return _currencyEn[c] ?? c;
}

/// تسمية حالة الطلب من ملف الترجمة (يسقط لتسمية الخادم)
String statusLabel(Tr tr, String status, [String? serverLabel]) {
  final k = 'status.$status';
  final v = tr.t(k);
  return v == k ? (serverLabel ?? status) : v;
}
