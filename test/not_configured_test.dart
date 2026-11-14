// رسالة «غير مربوط بالخادم»: العميل في نسخة الإصدار لا يرى أي مسار ملف، والمطوّر يرى كيف يربط التطبيق.
import 'package:abu_azzam/data/api_client.dart';
import 'package:abu_azzam/i18n/strings.dart';
import 'package:abu_azzam/ui/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  final bundle = loadStrings();
  const e = ApiException(ApiErrorKind.notConfigured);
  tearDown(() => showDevHints = true); // الاختبارات تعمل بنسخة التطوير

  test('نسخة الإصدار: «المتجر غير متاح حالياً، حاول لاحقاً» فقط، باللغتين', () {
    showDevHints = false;
    expect(errorText(Tr('ar', bundle), e), 'المتجر غير متاح حالياً، حاول لاحقاً');
    expect(errorText(Tr('en', bundle), e), 'The store is currently unavailable, please try again later');
  });

  test('نسخة التطوير: تلميح البناء بـ API_ORIGIN و SITE_KEY، باللغتين', () {
    showDevHints = true;
    expect(errorText(Tr('ar', bundle), e), 'ابنِ التطبيق بـ API_ORIGIN وSITE_KEY (انسخ الأمر من لوحة المنشأة ← تطبيقات الجوال)');
    expect(errorText(Tr('en', bundle), e), contains('API_ORIGIN and SITE_KEY'));
  });

  test('لا مسار ملف برمجي في أي من النصين', () {
    for (final lang in ['ar', 'en']) {
      for (final dev in [true, false]) {
        showDevHints = dev;
        final t = errorText(Tr(lang, bundle), e);
        expect(t, isNot(contains('.dart')));
        expect(t, isNot(contains('lib/')));
      }
    }
  });
}
