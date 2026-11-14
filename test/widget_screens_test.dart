// اختبارات الواجهة بالعربية والإنجليزية: الرئيسية، تفاصيل المنتج، والسلة (أرقام الخادم 620/62/15/573)،
// على هاتف 360dp وتابلت (أي تجاوز في التخطيط يُفشل الاختبار تلقائياً).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _cart573 = [
  {'product_id': 7, 'variant_id': 11, 'qty': 2, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '40', 'color': 'أسود', 'color_en': 'Black', 'color_hex': '#111111', 'max_qty': 3},
  {'product_id': 7, 'variant_id': 14, 'qty': 1, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '41', 'color': 'أبيض', 'color_en': 'White', 'color_hex': '#FFFFFF', 'max_qty': 3},
];

void main() {
  group('الرئيسية', () {
    testWidgets('بالعربية: الاسم والبانر والصفوف من store/home، والاتجاه RTL', (tester) async {
      final fake = await pumpStoreApp(tester, lang: 'ar');
      expect(find.text('أبو عزام للتجارة'), findsOneWidget);
      expect(find.text('تخفيضات الموسم'), findsOneWidget);
      expect(find.text('وصل حديثاً'), findsOneWidget);
      expect(find.text('الأقسام'), findsWidgets);
      expect(find.text('حذاء رياضي'), findsWidgets);
      expect(find.text('-20%'), findsWidgets);
      expect(find.text('الرئيسية'), findsOneWidget); // الشريط السفلي
      expect(find.text('المفضلة'), findsOneWidget);
      expect(directionOf(tester, find.text('وصل حديثاً')), TextDirection.rtl);
      expect(fake.requests.map((r) => r.url.path.split('/').last), containsAll(['home', 'categories', 'brands']));
    });

    testWidgets('بالإنجليزية: name_en/title_en والاتجاه LTR', (tester) async {
      await pumpStoreApp(tester, lang: 'en');
      expect(find.text('Abo Azzam For Trading'), findsOneWidget);
      expect(find.text('Season sale'), findsOneWidget);
      expect(find.text('New arrivals'), findsOneWidget);
      expect(find.text('Sport shoe'), findsWidgets);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('حذاء رياضي'), findsNothing);
      expect(directionOf(tester, find.text('New arrivals')), TextDirection.ltr);
    });

    testWidgets('زر التبديل يقلب اللغة والاتجاه فوراً', (tester) async {
      await pumpStoreApp(tester, lang: 'ar');
      await tester.tap(find.byKey(const Key('lang-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('New arrivals'), findsOneWidget);
      expect(directionOf(tester, find.text('New arrivals')), TextDirection.ltr);
    });

    testWidgets('تابلت 1024dp بلا تجاوز في التخطيط', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', size: const Size(1024, 1366));
      expect(find.text('وصل حديثاً'), findsOneWidget);
    });

    testWidgets('403 من الحارس ⇒ رسالة عامة مترجمة وزر إعادة المحاولة', (tester) async {
      final fake = FakeStore()..overrides['store/home'] = jsonResponse({'message': 'This action is unauthorized.'}, 403);
      await pumpStoreApp(tester, lang: 'ar', store: fake);
      expect(find.text('This action is unauthorized.'), findsNothing); // رد الحارس لا يُعرض خاماً
      expect(find.text('الخدمة غير متاحة حالياً، حاول لاحقاً'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });
  });

  group('تفاصيل المنتج', () {
    testWidgets('بالعربية: اختيار اللون والمقاس يعرض سعر المتغير ثم الإضافة للسلة', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/7');
      expect(find.text('حذاء رياضي'), findsWidgets);
      expect(find.text('حذاء مريح للمشي والجري'), findsOneWidget);
      expect(find.text('من 200.00 ر.س'), findsOneWidget);

      // بلا اختيار ⇒ تنبيه
      await tester.tap(find.byKey(const Key('add-to-cart')));
      await tester.pump();
      expect(find.text('اختر المقاس واللون أولاً'), findsOneWidget);

      await tester.tap(find.byTooltip('أبيض'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('size-41')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('size-41')));
      await tester.pump();
      expect(find.text('220.00 ر.س'), findsOneWidget);
      expect(find.text('متبقٍ 3 فقط'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-to-cart')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // انتهاء إخفاء التنبيه السابق
      expect(find.text('أُضيف المنتج إلى السلة'), findsOneWidget);
    });

    testWidgets('بالإنجليزية: الوصف واللون بالإنجليزية', (tester) async {
      await pumpStoreApp(tester, lang: 'en', initialLocation: '/product/7');
      expect(find.text('Sport shoe'), findsWidgets);
      expect(find.text('A comfortable shoe for walking and running'), findsOneWidget);
      await tester.tap(find.byTooltip('Black'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('size-40')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('size-40')));
      await tester.pump();
      expect(find.text('Color: Black'), findsOneWidget);
      expect(find.text('Only 3 left'), findsOneWidget);
      expect(find.text('200.00 ر.س'), findsOneWidget); // العملة كما أرسلها الخادم (لا تحويل تلقائي)
      expect(find.text('Add to cart'), findsOneWidget);
      expect(find.text('Reviews'), findsOneWidget);
    });
  });

  group('السلة', () {
    testWidgets('بالعربية: الأرقام من الخادم 620 − 62 + 15 = 573، والطلب يرسل المعرفات فقط', (tester) async {
      final fake = await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', prefs: {'cart.v1': jsonEncode(_cart573)});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('620.00 ر.س'), findsOneWidget);
      expect(find.text('-62.00 ر.س'), findsOneWidget);
      expect(find.text('15.00 ر.س'), findsOneWidget);
      expect(find.text('573.00 ر.س'), findsWidgets);
      final quoteReq = fake.requests.lastWhere((r) => r.url.path.endsWith('cart/quote'));
      final body = jsonDecode(quoteReq.body) as Map<String, dynamic>;
      expect(body['items'], [
        {'product_id': 7, 'variant_id': 11, 'qty': 2},
        {'product_id': 7, 'variant_id': 14, 'qty': 1},
      ]);
      expect(quoteReq.body.contains('price'), isFalse);
    });

    testWidgets('بالإنجليزية: Subtotal/Total والكوبون يُرسل للخادم', (tester) async {
      final fake = await pumpStoreApp(tester, lang: 'en', initialLocation: '/cart', prefs: {'cart.v1': jsonEncode(_cart573)});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('Sport shoe'), findsWidgets);
      await tester.enterText(find.byKey(const Key('coupon-field')), 'WELCOME10');
      await tester.tap(find.byKey(const Key('coupon-apply')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final last = jsonDecode(fake.requests.lastWhere((r) => r.url.path.endsWith('cart/quote')).body) as Map<String, dynamic>;
      expect(last['coupon'], 'WELCOME10');
      expect(find.text('Coupon WELCOME10 applied'), findsOneWidget);
      expect(find.text('Discount (WELCOME10)'), findsOneWidget);
    });

    testWidgets('السلة الفارغة', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart');
      expect(find.text('سلتك فارغة'), findsOneWidget);
    });
  });

  group('إتمام الطلب', () {
    testWidgets('بالعربية: البيانات ← اختيار «إرسال الطلب للتطبيق» ← رقم الطلب 1001 ورسالة الاستلام', (tester) async {
      final fake = await pumpStoreApp(tester, lang: 'ar', initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart573)});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('f-name')), 'سالم');
      await tester.enterText(find.byKey(const Key('f-phone')), '0551112222');
      await tester.enterText(find.byKey(const Key('f-city')), 'جدة');
      await tester.enterText(find.byKey(const Key('f-details')), 'شارع 10');
      await tester.dragUntilVisible(find.byKey(const Key('place-order')), find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('place-order')));
      await tester.pumpAndSettle();
      // القناتان مشغّلتان في config ⇒ نافذة الاختيار
      expect(find.text('إرسال الطلب عبر واتساب'), findsOneWidget);
      await tester.tap(find.byKey(const Key('channel-app')));
      await tester.pumpAndSettle();
      expect(find.text('تم استلام طلبك بنجاح، سوف نتواصل معك قريباً'), findsOneWidget);
      expect(find.text('#1001'), findsOneWidget);
      final order = jsonDecode(fake.requests.lastWhere((r) => r.url.path.endsWith('store/order')).body) as Map<String, dynamic>;
      expect(order['channel'], 'app');
      expect(order['coupon'], isNull);
      expect(order['address'], {'city': 'جدة', 'district': '', 'details': 'شارع 10'});
      expect(order.toString().contains('price'), isFalse);
    });

    testWidgets('بالإنجليزية: رفض الخادم يُعرض كما هو', (tester) async {
      final fake = FakeStore()..overrides['store/order'] = jsonResponse({'ok': false, 'error': 'Only 1 of «Sport shoe» is available'}, 422);
      await pumpStoreApp(tester, lang: 'en', initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart573)}, store: fake);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('f-name')), 'Salem');
      await tester.enterText(find.byKey(const Key('f-phone')), '0551112222');
      await tester.enterText(find.byKey(const Key('f-city')), 'Jeddah');
      await tester.enterText(find.byKey(const Key('f-details')), 'Street 10');
      await tester.dragUntilVisible(find.byKey(const Key('place-order')), find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('place-order')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('channel-app')));
      await tester.pumpAndSettle();
      expect(find.text('Only 1 of «Sport shoe» is available'), findsOneWidget);
    });
  });

  testWidgets('تفاصيل المنتج على تابلت (عمودان) بلا تجاوز', (tester) async {
    await pumpStoreApp(tester, lang: 'en', initialLocation: '/product/7', size: const Size(1024, 1366));
    expect(find.text('Sport shoe'), findsWidgets);
    expect(find.text('Add to cart'), findsOneWidget);
  });

  testWidgets('can_order=false ⇒ المتجر للتصفح وإتمام الطلب مخفي', (tester) async {
    final fake = FakeStore()
      ..overrides['store/config'] = {
        'ok': true,
        'config': {'currency': 'ر.س', 'app_orders': true, 'can_order': false, 'delivery': {'mode': 'fixed', 'fee': 15}},
      };
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', prefs: {'cart.v1': jsonEncode(_cart573)}, store: fake);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('checkout-btn')), findsNothing);
    expect(find.byKey(const Key('view-only')), findsOneWidget);
    expect(find.text('573.00 ر.س'), findsWidgets); // الأسعار ما زالت تُعرض للتصفح
  });

  testWidgets('حقل الجوال يعرض الصيغة الدولية برمز الدولة من config', (tester) async {
    final fake = FakeStore()
      ..overrides['store/config'] = {
        'ok': true,
        'config': {'currency': 'ر.ي', 'app_orders': true, 'country_code': '967', 'delivery': {'mode': 'fixed', 'fee': 15}},
      };
    await pumpStoreApp(tester, lang: 'en', initialLocation: '/checkout', prefs: {'cart.v1': jsonEncode(_cart573)}, store: fake);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-phone')), '777123456');
    await tester.pump();
    expect(find.text('Will be sent as: +967777123456'), findsOneWidget);
  });

  testWidgets('طلباتي بلا دخول ⇒ لا طلبات ضيف، ودعوة للدخول', (tester) async {
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/orders', prefs: {'orders.saved': jsonEncode([{'number': 1001, 'token': 'x' * 32, 'at': ''}])});
    expect(find.text('طلب #1001'), findsNothing);
    expect(find.text('تتبع طلب أرسلته من هذا الجهاز'), findsOneWidget);
  });

  testWidgets('المفضلة بلا دخول ⇒ رسالة المواصفات', (tester) async {
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/favorites');
    expect(find.text('يجب عليك تسجيل الدخول من أجل عرض المنتجات في المفضلة'), findsOneWidget);
  });
}
