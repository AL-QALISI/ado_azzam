// «أقل كمية للشراء» و«خطوة الكمية» (min_qty / qty_step) و«البيع بالجملة فقط» (sale_mode).
// التطبيق يحسّن التجربة فقط؛ الخادم هو الحكم ويرفض الكمية المخالفة في cart/quote و order.
import 'dart:convert';

import 'package:abu_azzam/app.dart';
import 'package:abu_azzam/data/models.dart';
import 'package:abu_azzam/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

/// إعدادات متجر جملة: سقف السطر 99 (حتى لا يمنع السقف المحلي 12 قطعة)
Map<String, Object> _config({String? saleMode}) => {
      'ok': true,
      'config': {
        ...(configJson['config']! as Map<String, Object>),
        'max_line_qty': 99,
        'max_order_qty': 500,
        'sale_mode': ?saleMode,
      },
    };

/// هندول أطفال: جملة من 12 قطعة بمضاعفات 6، متغيّر واحد بمخزون 100
const _hindolCard = {
  'id': 21,
  'name': 'هندول أطفال',
  'name_en': 'Kids hindol',
  'image': null,
  'price': 15,
  'compare_price': null,
  'discount_percent': 0,
  'is_new': false,
  'is_best_seller': false,
  'rating': 0,
  'rating_count': 0,
  'in_stock': true,
  'category_id': 3,
  'brand': null,
  'min_qty': 12,
  'qty_step': 6,
};

final _hindolJson = {
  'ok': true,
  'product': {
    ..._hindolCard,
    'description': 'هندول قطني للأطفال',
    'description_en': 'Cotton kids hindol',
    'images': <String>[],
    'sizes': <String>[],
    'colors': <Object>[],
    'variants': [
      {'id': 31, 'size': null, 'color': null, 'price': 15, 'available': true, 'max_qty': 100, 'sku': 'HN-1'},
    ],
    'reviews': <Object>[],
    'rating_breakdown': <String, int>{},
  },
};

Map<String, Object?> _cartLine({int qty = 2, int? min, int? step}) => {
      'product_id': 21,
      'variant_id': 31,
      'qty': qty,
      'name': 'هندول أطفال',
      'name_en': 'Kids hindol',
      'max_qty': 100,
      'min_qty': ?min,
      'qty_step': ?step,
    };

Map<String, Object> _quote({required int qty, String? error, Map<String, Object>? extra}) => {
      'ok': error == null,
      'errors': [?error],
      'lines': [
        {
          'product_id': 21,
          'variant_id': 31,
          'name': 'هندول أطفال',
          'name_en': 'Kids hindol',
          'unit_price': 15,
          'qty': qty,
          'line_total': 15 * qty,
          'max_qty': 100,
          'error': error,
          ...?extra,
        },
      ],
      'subtotal': 15 * qty,
      'discount': 0,
      'type': 'delivery',
      'delivery_fee': 15,
      'total': 15 * qty + 15,
      'currency': 'ر.س',
    };

FakeStore _wholesaleStore({String? saleMode = 'wholesale'}) => FakeStore()
  ..overrides['store/config'] = _config(saleMode: saleMode)
  ..overrides['store/products/21'] = _hindolJson;

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(StoreApp)));

String _qtyText(WidgetTester tester) => tester.widget<Text>(find.descendant(of: find.byKey(const Key('product-qty')), matching: find.byKey(const Key('qty-value')))).data!;

IconButton _btn(WidgetTester tester, String key, {Finder? within}) => tester.widget<IconButton>(
      within == null ? find.byKey(Key(key)) : find.descendant(of: within, matching: find.byKey(Key(key))),
    );

void main() {
  group('قراءة الحقول والقيم الافتراضية', () {
    test('غياب min_qty و qty_step ⇒ 1 و 1 (السلوك القديم)', () {
      final c = ProductCard.fromJson(Map<String, dynamic>.from(shoeCard));
      expect(c.minQty, 1);
      expect(c.qtyStep, 1);
      expect(c.qtyRule.isDefault, isTrue);
      final p = ProductDetail.fromJson(Map<String, dynamic>.from(productJson['product'] as Map));
      expect(p.variants.first.minQty, isNull); // غياب حقل المتغيّر ⇒ قاعدة المنتج
      expect(p.ruleFor(p.variants.first), QtyRule.none);
    });

    test('القيم من الخادم، والقيمة غير الصالحة (0، سالب، نص) ⇒ 1', () {
      final c = ProductCard.fromJson(Map<String, dynamic>.from(_hindolCard));
      expect(c.qtyRule, const QtyRule(min: 12, step: 6));
      expect(ProductCard.fromJson({'id': 1, 'min_qty': 0, 'qty_step': -3}).qtyRule, QtyRule.none);
      // الحد غير صالح ⇒ 1، ثم يُقرَّب لأعلى إلى أقرب مضاعف للخطوة ⇒ 6
      expect(ProductCard.fromJson({'id': 1, 'min_qty': 'abc', 'qty_step': '6'}).qtyRule.min, 6);
    });

    test('حقول المتغيّر تتقدّم على حقول المنتج (كل حقل وحده)', () {
      final p = ProductDetail.fromJson({
        ..._hindolCard,
        'sizes': ['S', 'L'],
        'variants': [
          {'id': 1, 'size': 'S', 'price': 15, 'available': true, 'max_qty': 50},
          {'id': 2, 'size': 'L', 'price': 18, 'available': true, 'max_qty': 50, 'min_qty': 24},
        ],
      });
      expect(p.ruleForId(1), const QtyRule(min: 12, step: 6));
      expect(p.ruleForId(2), const QtyRule(min: 24, step: 6));
      expect(p.variantHasRule(1), isFalse);
      expect(p.variantHasRule(2), isTrue);
    });

    test('sale_mode: الافتراضي retail، و wholesale و both، وغير المعروف ⇒ retail', () {
      expect(StoreConfig.fromJson(const {}).saleMode, 'retail');
      expect(StoreConfig.fromJson(const {}).wholesaleOnly, isFalse);
      expect(StoreConfig.fromJson(const {'sale_mode': 'wholesale'}).wholesaleOnly, isTrue);
      expect(StoreConfig.fromJson(const {'sale_mode': 'both'}).saleMode, 'both');
      expect(StoreConfig.fromJson(const {'sale_mode': 'xyz'}).saleMode, 'retail');
    });

    test('سطر عرض السعر: min_qty اختياري (غيابه ⇒ لا قاعدة)', () {
      expect(QuoteLine.fromJson(const {'product_id': 1}).qtyRule, isNull);
      expect(QuoteLine.fromJson(const {'product_id': 1, 'min_qty': 12, 'qty_step': 6}).qtyRule, const QtyRule(min: 12, step: 6));
    });

    test('السلة المحفوظة القديمة (بلا min_qty) تُقرأ بقاعدة 1 و 1', () {
      final l = CartLine.fromJson(const {'product_id': 7, 'variant_id': 11, 'qty': 2, 'name': 'x'})!;
      expect(l.rule, QtyRule.none);
      final l2 = CartLine.fromJson(_cartLine(qty: 12, min: 12, step: 6))!;
      expect(l2.rule, const QtyRule(min: 12, step: 6));
      expect(CartLine.fromJson(l2.toJson())!.rule, const QtyRule(min: 12, step: 6));
    });
  });

  group('حساب العداد (QtyRule)', () {
    const r = QtyRule(min: 12, step: 6);
    test('من 12 بخطوة 6: 12 ← 18 ← 24، والنقص لا ينزل تحت 12', () {
      expect(r.next(12), 18);
      expect(r.next(18), 24);
      expect(r.prev(24), 18);
      expect(r.prev(18), 12);
      expect(r.prev(12), 12);
      expect(r.prev(5), 12);
    });

    test('أقرب كمية مسموحة: تحت الحد ⇒ 12، وخارج الخطوة ⇒ المضاعف التالي', () {
      expect(r.normalize(1), 12);
      expect(r.normalize(12), 12);
      expect(r.normalize(14), 18);
      expect(r.normalize(18), 18);
      expect(r.allows(18), isTrue);
      expect(r.allows(20), isFalse);
      expect(r.maxWithin(29), 24);
      expect(r.maxWithin(10), isNull);
    });

    test('القاعدة الافتراضية تطابق السلوك القديم', () {
      expect(QtyRule.none.next(1), 2);
      expect(QtyRule.none.prev(3), 2);
      expect(QtyRule.none.prev(1), 1);
      expect(CartNotifier.fitQty(7, QtyRule.none, 3, 999), 3); // clamp(1, cap) كالسابق
      expect(CartNotifier.fitQty(14, r, 100, 999), 18);
      expect(CartNotifier.fitQty(40, r, 29, 999), 24);
    });
  });

  group('صفحة المنتج', () {
    testWidgets('بالعربية: «البيع بالجملة فقط» والنص تحت السعر، والعداد 12 ← 18 ← 24 ولا ينزل تحت 12', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/21', store: _wholesaleStore());
      expect(find.text('البيع بالجملة فقط'), findsOneWidget);
      expect(find.text('أقل كمية: 12 قطعة · تُباع بمضاعفات 6'), findsOneWidget);
      expect(_qtyText(tester), '12');
      expect(_btn(tester, 'qty-minus').onPressed, isNull); // معطّل عند أقل كمية

      await tester.tap(find.byKey(const Key('qty-plus')));
      await tester.pump();
      expect(_qtyText(tester), '18');
      await tester.tap(find.byKey(const Key('qty-plus')));
      await tester.pump();
      expect(_qtyText(tester), '24');
      await tester.tap(find.byKey(const Key('qty-minus')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('qty-minus')));
      await tester.pump();
      expect(_qtyText(tester), '12');
      expect(_btn(tester, 'qty-minus').onPressed, isNull);

      await tester.tap(find.byKey(const Key('add-to-cart')));
      await tester.pump();
      final line = _container(tester).read(cartProvider).single;
      expect(line.qty, 12);
      expect(line.rule, const QtyRule(min: 12, step: 6));
    });

    testWidgets('بالإنجليزية: Wholesale only و Minimum order: 12 pcs', (tester) async {
      await pumpStoreApp(tester, lang: 'en', initialLocation: '/product/21', store: _wholesaleStore());
      expect(find.text('Wholesale only'), findsOneWidget);
      expect(find.text('Minimum order: 12 pcs · Sold in multiples of 6'), findsOneWidget);
      expect(_qtyText(tester), '12');
    });

    testWidgets('sale_mode=both ⇒ لا شريط الجملة، والنص تحت السعر باقٍ', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/21', store: _wholesaleStore(saleMode: 'both'));
      expect(find.byKey(const Key('wholesale-notice')), findsNothing);
      expect(find.byKey(const Key('qty-rule-hint')), findsOneWidget);
    });

    testWidgets('بلا الحقول: لا نص ولا شريط، والعداد من 1 بخطوة 1 كالسابق', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/7');
      expect(find.byKey(const Key('qty-rule-hint')), findsNothing);
      expect(find.byKey(const Key('wholesale-notice')), findsNothing);
      expect(_qtyText(tester), '1');
      expect(_btn(tester, 'qty-minus').onPressed, isNull);
    });
  });

  group('الرئيسية', () {
    testWidgets('wholesale ⇒ «البيع بالجملة فقط» في الرئيسية، و retail ⇒ لا شيء', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', store: _wholesaleStore());
      expect(find.text('البيع بالجملة فقط'), findsOneWidget);
    });

    testWidgets('الافتراضي (sale_mode غائب) ⇒ لا شريط', (tester) async {
      await pumpStoreApp(tester, lang: 'ar');
      expect(find.byKey(const Key('wholesale-notice')), findsNothing);
    });
  });

  group('السلة المحفوظة: رفع الكمية لأقرب كمية مسموحة', () {
    testWidgets('فتح المنتج بعد تحديث بياناته ⇒ السطر 2 يصير 12 مع إشعار', (tester) async {
      await pumpStoreApp(
        tester,
        lang: 'ar',
        initialLocation: '/product/21',
        store: _wholesaleStore(),
        prefs: {'cart.v1': jsonEncode([_cartLine(qty: 2)])},
      );
      final line = _container(tester).read(cartProvider).single;
      expect(line.qty, 12);
      expect(line.rule, const QtyRule(min: 12, step: 6));
      expect(find.text('عُدّلت كمية «هندول أطفال» إلى 12 حسب قواعد البيع'), findsOneWidget);
    });

    testWidgets('كمية خارج الخطوة (14) ⇒ 18', (tester) async {
      await pumpStoreApp(
        tester,
        lang: 'en',
        initialLocation: '/product/21',
        store: _wholesaleStore(),
        prefs: {'cart.v1': jsonEncode([_cartLine(qty: 14)])},
      );
      expect(_container(tester).read(cartProvider).single.qty, 18);
      expect(find.text('Quantity of "Kids hindol" adjusted to 18 per the sales rules'), findsOneWidget);
    });

    testWidgets('بطاقات الرئيسية تحمل min_qty ⇒ الرفع من الرئيسية', (tester) async {
      final fake = _wholesaleStore()
        ..overrides['store/home'] = {
          ...homeJson,
          'rows': [
            {'id': 9, 'title': 'جملة', 'title_en': 'Wholesale', 'type': 'manual', 'ref_id': null, 'products': [_hindolCard]},
          ],
        };
      await pumpStoreApp(tester, lang: 'ar', store: fake, prefs: {'cart.v1': jsonEncode([_cartLine(qty: 3)])});
      expect(_container(tester).read(cartProvider).single.qty, 12);
    });

    testWidgets('عرض السعر يحمل min_qty (اختياري) ⇒ الرفع من السلة', (tester) async {
      final fake = _wholesaleStore()..overrides['store/cart/quote'] = _quote(qty: 12, extra: {'min_qty': 12, 'qty_step': 6});
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', store: fake, prefs: {'cart.v1': jsonEncode([_cartLine(qty: 5)])});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(_container(tester).read(cartProvider).single.qty, 12);
      expect(find.text('أقل كمية: 12 قطعة · تُباع بمضاعفات 6'), findsOneWidget);
    });

    testWidgets('السلة: العداد بخطوة 6، والنقص عند 12 يحذف السطر بعد تأكيد بنافذة التطبيق', (tester) async {
      final fake = _wholesaleStore()..overrides['store/cart/quote'] = _quote(qty: 12);
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', store: fake, prefs: {'cart.v1': jsonEncode([_cartLine(qty: 12, min: 12, step: 6)])});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('qty-plus')));
      await tester.pump();
      expect(_container(tester).read(cartProvider).single.qty, 18);
      await tester.tap(find.byKey(const Key('qty-minus')));
      await tester.pump();
      expect(_container(tester).read(cartProvider).single.qty, 12);

      // عند 12: النقص لا يُنزل الكمية، بل يسأل عن الحذف
      await tester.tap(find.byKey(const Key('qty-minus')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('حذف «هندول أطفال» من السلة؟'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(_container(tester).read(cartProvider).single.qty, 12);

      await tester.tap(find.byKey(const Key('qty-minus')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد'));
      await tester.pumpAndSettle();
      expect(_container(tester).read(cartProvider), isEmpty);
    });
  });

  group('رفض الخادم للكمية يُعرض كما هو', () {
    testWidgets('السلة: خطأ السطر من cart/quote', (tester) async {
      const msg = 'أقل كمية لـ«هندول أطفال» 12 قطعة';
      final fake = _wholesaleStore()..overrides['store/cart/quote'] = _quote(qty: 5, error: msg);
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', store: fake, prefs: {'cart.v1': jsonEncode([_cartLine(qty: 5)])});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text(msg), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('checkout-btn'))).onPressed, isNull);
    });

    testWidgets('إتمام الطلب: رد 422 من store/order', (tester) async {
      const msg = 'Minimum quantity for «Kids hindol» is 12 pieces';
      final fake = _wholesaleStore()
        ..overrides['store/cart/quote'] = _quote(qty: 12)
        ..overrides['store/order'] = jsonResponse({'ok': false, 'error': msg}, 422);
      await pumpStoreApp(tester, lang: 'en', initialLocation: '/checkout', store: fake, prefs: {'cart.v1': jsonEncode([_cartLine(qty: 12, min: 12, step: 6)])});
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
      expect(find.text(msg), findsOneWidget);
    });
  });
}
