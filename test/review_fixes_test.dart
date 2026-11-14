// إصلاحات مراجعة الجودة: الموقع في «التوصيل القائم»، العنوان المحفوظ في عرض السعر، انتهاء الجلسة،
// إعادة عرض السعر قبل الإرسال، التقييم بلا قيم افتراضية، واتساب من الخادم، الخزنة الآمنة.
import 'dart:convert';

import 'package:abu_azzam/data/models.dart';
import 'package:abu_azzam/data/prefs.dart';
import 'package:abu_azzam/data/vault.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

const _cart = [
  {'product_id': 7, 'variant_id': 11, 'qty': 2, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '40', 'color': 'أسود', 'max_qty': 3},
  {'product_id': 7, 'variant_id': 14, 'qty': 1, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '41', 'color': 'أبيض', 'max_qty': 3},
];

Map<String, Object> _cfg(Map<String, Object?> extra) => {
      'ok': true,
      'config': {...Map<String, Object?>.from(configJson['config']! as Map), ...extra},
    };

/// عرض سعر «التوصيل القائم»: بلا إحداثيات ⇒ ok:false بخطأ الموقع وحده؛ بها ⇒ مثال 573
Object _existingQuote(http.Request r) {
  final b = jsonDecode(r.body) as Map<String, dynamic>;
  if (b['lat'] == null) {
    return {...quote573Json, 'ok': false, 'errors': ['حدّد موقع التوصيل على الخريطة'], 'delivery_fee': 0, 'total': 558};
  }
  return quote573Json;
}

final _customer = jsonEncode({
  'name': 'سالم',
  'phone': '0551112222',
  'phone_verified': true,
  'store_favorites': [],
  'addresses': [
    {'id': 4, 'label': 'المنزل', 'district': 'الصفا', 'details': 'شارع 10', 'lat': 21.5, 'lng': 39.2, 'default': true},
  ],
});

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  group('التوصيل القائم (الموقع)', () {
    test('Quote.needsLocation: المانع الوحيد هو الموقع', () {
      final q = Quote.fromJson({...quote573Json, 'ok': false, 'errors': ['حدّد موقع التوصيل على الخريطة']});
      expect(q.needsLocation(modeNeedsLocation: true, hasLocation: false), isTrue);
      expect(q.needsLocation(modeNeedsLocation: true, hasLocation: true), isFalse);
      expect(q.needsLocation(modeNeedsLocation: false, hasLocation: false), isFalse);
      final lineErr = Quote.fromJson({
        ...quote573Json,
        'ok': false,
        'errors': ['المتوفر 1 فقط'],
        'lines': [
          {...(quote573Json['lines']! as List).first as Map, 'error': 'المتوفر 1 فقط'},
        ],
      });
      expect(lineErr.needsLocation(modeNeedsLocation: true, hasLocation: false), isFalse);
      expect(Quote.fromJson({'ok': false, 'need_location': true}).needsLocation(modeNeedsLocation: false, hasLocation: true), isTrue);
    });

    testWidgets('السلة: زر «تحديد موقعي» ظاهر و«إتمام الطلب» غير معطّل بسبب الموقع وحده', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _cfg({'delivery': {'mode': 'existing', 'fee': 0}})
        ..overrides['store/cart/quote'] = _existingQuote;
      await pumpStoreApp(tester, initialLocation: '/cart', prefs: {'cart.v1': jsonEncode(_cart)}, store: fake);
      await _settle(tester);
      expect(find.byKey(const Key('cart-locate')), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('checkout-btn'))).onPressed, isNotNull);
    });

    testWidgets('الإتمام بعنوان محفوظ: إحداثياته تُرسل في عرض السعر (لا موقع الجهاز) فيُفعّل الإرسال', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _cfg({'delivery': {'mode': 'existing', 'fee': 0}})
        ..overrides['store/cart/quote'] = _existingQuote;
      await pumpStoreApp(tester,
          initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart)}, secrets: {Vault.kToken: 'dev-1', Vault.kCustomer: _customer}, store: fake);
      await _settle(tester);
      final last = jsonDecode(fake.requests.lastWhere((r) => r.url.path.endsWith('cart/quote')).body) as Map<String, dynamic>;
      expect(last['lat'], 21.5);
      expect(last['lng'], 39.2);
      expect(fake.requests.lastWhere((r) => r.url.path.endsWith('cart/quote')).headers['X-ZS-Device'], 'dev-1');
      expect(find.byKey(const Key('checkout-locate')), findsNothing);
      expect(find.text('573.00 ر.س'), findsWidgets);
    });
  });

  testWidgets('انتهاء الجلسة (401) عند الإرسال ⇒ مسح الجلسة، ظهور حقل الجوال، ورسالة الدخول أو الضيف', (tester) async {
    final fake = FakeStore()..overrides['store/order'] = jsonResponse({'message': 'Unauthenticated.'}, 401);
    await pumpStoreApp(tester,
        initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart)}, secrets: {Vault.kToken: 'dev-1', Vault.kCustomer: _customer}, store: fake);
    await _settle(tester);
    expect(find.byKey(const Key('f-phone')), findsNothing); // جوال موثّق
    await tester.dragUntilVisible(find.byKey(const Key('place-order')), find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('channel-app')));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.byKey(const Key('session-expired')), find.byType(ListView), const Offset(0, 300));
    expect(find.text('انتهت الجلسة، سجّل الدخول من جديد أو أكمل كضيف'), findsOneWidget);
    expect(find.byKey(const Key('f-phone')), findsOneWidget);
  });

  testWidgets('تغيّر الإجمالي بين العرض والإرسال ⇒ تنبيه، والإلغاء لا يرسل الطلب', (tester) async {
    var changed = false;
    final fake = FakeStore()..overrides['store/cart/quote'] = (http.Request r) => changed ? {...quote573Json, 'total': 600, 'delivery_fee': 42} : quote573Json;
    await pumpStoreApp(tester, initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart)}, store: fake);
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('f-name')), 'سالم');
    await tester.enterText(find.byKey(const Key('f-phone')), '0551112222');
    await tester.enterText(find.byKey(const Key('f-city')), 'جدة');
    await tester.enterText(find.byKey(const Key('f-details')), 'شارع 10');
    await tester.dragUntilVisible(find.byKey(const Key('place-order')), find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('573.00 ر.س'), findsWidgets);
    changed = true; // تغيّر السعر على الخادم بعد عرضه
    await tester.tap(find.byKey(const Key('place-order')));
    await tester.pumpAndSettle();
    expect(find.text('تغيّر الإجمالي من 573.00 ر.س إلى 600.00 ر.س. هل تريد المتابعة؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(fake.requests.where((r) => r.url.path.endsWith('store/order')), isEmpty);
  });

  testWidgets('حقل الجوال: يُرسل الرقم بالصيغة الدولية نفسها المعروضة في النص المساعد', (tester) async {
    final fake = FakeStore()..overrides['store/config'] = _cfg({'country_code': '967', 'whatsapp_orders': false});
    await pumpStoreApp(tester, initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart)}, store: fake);
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('f-name')), 'سالم');
    await tester.enterText(find.byKey(const Key('f-phone')), '777123456');
    await tester.enterText(find.byKey(const Key('f-city')), 'صنعاء');
    await tester.enterText(find.byKey(const Key('f-details')), 'شارع 10');
    await tester.pump();
    expect(find.text('سيُرسل بالصيغة الدولية: +967777123456'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const Key('place-order')), find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-order'))); // قناة واحدة (app) ⇒ بلا نافذة اختيار
    await tester.pumpAndSettle();
    final body = jsonDecode(fake.requests.lastWhere((r) => r.url.path.endsWith('store/order')).body) as Map<String, dynamic>;
    expect(body['phone'], '+967777123456');
    expect(find.text('#1001'), findsOneWidget);
  });

  testWidgets('التقييم: لا نجوم ولا نص افتراضي، والإرسال معطّل حتى يختار العميل النجوم', (tester) async {
    await pumpStoreApp(tester, initialLocation: '/product/7', secrets: {Vault.kToken: 'dev-1', Vault.kCustomer: _customer});
    await tester.dragUntilVisible(find.text('اكتب تقييماً'), find.byType(ListView), const Offset(0, -300));
    await tester.drag(find.byType(ListView), const Offset(0, -250)); // فوق شريط «أضف إلى السلة»
    await tester.pumpAndSettle();
    await tester.tap(find.text('اكتب تقييماً'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)));
    expect(field.controller!.text, isEmpty);
    expect(find.text('اختر عدد النجوم'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('review-send'))).onPressed, isNull);
    await tester.tap(find.byKey(const Key('star-4')));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('review-send'))).onPressed, isNotNull);
  });

  group('واتساب من إعدادات الخادم', () {
    testWidgets('بلا رقم في config ⇒ لا زر عائم ولا «اسأل عبر واتساب»', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _cfg({'whatsapp': null});
      await pumpStoreApp(tester, store: fake);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('برقم في config ⇒ الزر العائم ظاهر', (tester) async {
      await pumpStoreApp(tester);
      expect(find.byType(FloatingActionButton), findsOneWidget);
    });
  });

  test('الخزنة: ترحيل رمز الجهاز ورموز التتبع من shared_preferences ثم حذفها منها', () async {
    SharedPreferences.setMockInitialValues({
      'session.token': 'old-dev',
      'orders.saved': '[{"number":1001,"token":"t","at":""}]',
      'lang': 'ar',
    });
    final prefs = await Prefs.open();
    final backend = MemoryBackend();
    final v = await Vault.open(backend, prefs);
    expect(v.get(Vault.kToken), 'old-dev');
    expect(backend.data[Vault.kOrders], contains('1001'));
    expect(prefs.getString('session.token'), isNull);
    expect(prefs.getString('orders.saved'), isNull);
    expect(prefs.getString('lang'), 'ar'); // غير الحساس يبقى
    await v.set(Vault.kToken, null);
    expect(backend.data.containsKey(Vault.kToken), isFalse);
  });

  testWidgets('رمز الجهاز يُرسل من أول طلب (قبل فتح الحساب)', (tester) async {
    final fake = await pumpStoreApp(tester, secrets: {Vault.kToken: 'dev-9'});
    expect(fake.requests.first.headers['X-ZS-Device'], 'dev-9');
  });
}
