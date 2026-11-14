// إصلاحات مراجعة 7bec779..646bbf3: الشكل بالخط العادي، وقواعد البيع بدالة واحدة (fitQty) مستقلة عن ترتيب الوصول،
// والتكبير غير الخطي، وصفحة المنتج عند عدم توفر كمية مسموحة، وحذف السطر بالتأكيد، والبنود الصغيرة.
import 'dart:convert';

import 'package:abu_azzam/app.dart';
import 'package:abu_azzam/data/models.dart';
import 'package:abu_azzam/data/prefs.dart';
import 'package:abu_azzam/data/vault.dart';
import 'package:abu_azzam/state/providers.dart';
import 'package:abu_azzam/ui/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

const _rule = QtyRule(min: 12, step: 6);

Map<String, Object> _config(int maxLine) => {
      'ok': true,
      'config': {...(configJson['config']! as Map<String, Object>), 'max_line_qty': maxLine, 'max_order_qty': 5000},
    };

/// هندول: 12 بخطوة 6، بثلاثة متغيّرات (مخزون [stock] لكل منها)
Map<String, Object> _hindol({int stock = 100}) => {
      'ok': true,
      'product': {
        'id': 21,
        'name': 'هندول أطفال',
        'name_en': 'Kids hindol',
        'price': 15,
        'in_stock': true,
        'min_qty': 12,
        'qty_step': 6,
        'sizes': ['2', '4', '6'],
        'colors': <Object>[],
        'variants': [
          for (final (i, s) in ['2', '4', '6'].indexed) {'id': 31 + i, 'size': s, 'price': 15, 'available': true, 'max_qty': stock},
        ],
      },
    };

Map<String, Object?> _line(int vid, int qty, {int pid = 21, int? maxQty, String name = 'هندول أطفال', String nameEn = 'Kids hindol'}) => {
      'product_id': pid,
      'variant_id': vid,
      'qty': qty,
      'name': name,
      'name_en': nameEn,
      'max_qty': maxQty ?? 100,
    };

ProviderContainer _app(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(StoreApp)));

/// حاوية Riverpod بلا واجهة: للتحكم بترتيب وصول بيانات المنتج والإعدادات
Future<ProviderContainer> _container(FakeStore fake, List<Map<String, Object?>> cart) async {
  SharedPreferences.setMockInitialValues({'lang': 'ar', 'cart.v1': jsonEncode(cart)});
  final p = await Prefs.open();
  final vault = await Vault.open(MemoryBackend(const {}), p);
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      prefsProvider.overrideWithValue(p),
      stringsBundleProvider.overrideWithValue(loadStrings()),
      vaultProvider.overrideWithValue(vault),
      apiClientProvider.overrideWithValue(fake.api()),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// طرف العنصر في اتجاه النهاية: يسار الشاشة بالعربية، ويمينها بالإنجليزية
double _endEdge(WidgetTester tester, Finder f, bool rtl) => rtl ? tester.getRect(f).left : tester.getRect(f).right;

/// طرف أقرب حاوية صف (Row، أو LayoutBuilder في EndRow وبنود الملخّص) في اتجاه النهاية.
/// بنود الملخّص صفٌّ واحد إن اتسعت، وإلا فالبند فوق والمبلغ تحته — والمبلغ في الطرف في الحالتين.
/// (خط الاختبار Ahem أعرض من Cairo، فقد يأخذ بند الخصم الشكل الثاني هنا.)
double _rowEnd(WidgetTester tester, Finder f, bool rtl) =>
    _endEdge(tester, find.ancestor(of: f, matching: find.byWidgetPredicate((w) => w is Row || w is LayoutBuilder)).first, rtl);

class _NonLinearScaler extends TextScaler {
  const _NonLinearScaler();
  // مثل أندرويد 14: الخطوط الصغيرة تكبر ×2، وما فوق 14 يكبر أقل (×1.2)
  @override
  double scale(double fontSize) => fontSize <= 14 ? fontSize * 2 : 28 + (fontSize - 14) * 1.2;
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => 2;
}

void main() {
  group('1) الشكل بالخط العادي كما كان: المبلغ والأزرار ملتصقة بطرف الصف', () {
    for (final lang in ['ar', 'en']) {
      final rtl = lang == 'ar';
      testWidgets('السلة ($lang): المبالغ وزر «إتمام الطلب»', (tester) async {
        await pumpStoreApp(tester, lang: lang, initialLocation: '/cart', prefs: {
          'cart.v1': jsonEncode([
            _line(11, 2, pid: 7, maxQty: 3, name: 'حذاء رياضي', nameEn: 'Sport shoe'),
          ]),
        });
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        for (final k in ['sum-subtotal', 'sum-discount', 'sum-delivery', 'sum-total']) {
          final f = find.byKey(Key(k));
          expect(_endEdge(tester, f, rtl), closeTo(_rowEnd(tester, f, rtl), 0.5), reason: k);
        }
        final btn = find.byKey(const Key('checkout-btn'));
        // ملتصق بالطرف (مع Flexible بجانب Expanded كان ينتقل لمنتصف الصف فلا يبلغ طرفه)
        expect(_endEdge(tester, btn, rtl), closeTo(_rowEnd(tester, btn, rtl), 0.5));
      });

      testWidgets('الحساب ($lang): زر «دخول» في الطرف', (tester) async {
        await pumpStoreApp(tester, lang: lang, initialLocation: '/account');
        final btn = find.byKey(const Key('login-btn'));
        expect(_endEdge(tester, btn, rtl), closeTo(_rowEnd(tester, btn, rtl), 0.5));
      });

      testWidgets('المنتج ($lang): «اكتب تقييماً» في الطرف، والتاريخ في طرف رأس التقييم', (tester) async {
        await pumpStoreApp(tester, lang: lang, initialLocation: '/product/7');
        final btn = find.byKey(const Key('review-write'));
        await tester.ensureVisible(btn);
        await tester.pumpAndSettle();
        expect(_endEdge(tester, btn, rtl), closeTo(_rowEnd(tester, btn, rtl), 0.5));
        final date = find.byKey(const Key('review-date'));
        expect(_endEdge(tester, date, rtl), closeTo(_rowEnd(tester, date, rtl), 0.5));
        // التاريخ منفصل عن الاسم: بين آخر حرف من الاسم وبداية التاريخ مسافة واضحة (لا يلتصق به كما في Wrap)
        final name = find.text('س***');
        final nameText = tester.renderObject<RenderParagraph>(find.descendant(of: name, matching: find.byType(RichText)).first);
        final nameWidth = nameText.getMaxIntrinsicWidth(double.infinity);
        final nameStart = rtl ? tester.getRect(name).right : tester.getRect(name).left;
        final dateStart = rtl ? tester.getRect(date).right : tester.getRect(date).left;
        final gap = (dateStart - nameStart).abs() - nameWidth;
        expect(gap, greaterThan(20));
      });
    }
  });

  group('2) قواعد البيع بدالة واحدة fitQty — النتيجة واحدة أياً وصل أولاً', () {
    test('fitQty: قرّب لأعلى، وفوق الحد ⇒ أكبر كمية مسموحة تحته، ولا كمية مسموحة ⇒ null', () {
      expect(CartNotifier.fitQty(19, _rule, 0, 20), 18);
      expect(CartNotifier.fitQty(30, _rule, 0, 20), 18);
      expect(CartNotifier.fitQty(2, _rule, 0, 20), 12);
      expect(CartNotifier.fitQty(14, _rule, 0, 999), 18);
      expect(CartNotifier.fitQty(12, _rule, 5, 999), isNull); // المخزون 5 < أقل كمية 12
      expect(CartNotifier.fitQty(12, _rule, 0, 10), isNull); // السقف 10 < أقل كمية 12
    });

    final cart = [_line(31, 19), _line(32, 30), _line(33, 2)];

    test('بيانات المنتج أولاً ثم الإعدادات: 19 و30 و2 ⇒ 18 و18 و12', () async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      final c = await _container(fake, cart);
      final n = c.read(cartProvider.notifier);
      final p = ProductDetail.fromJson(_hindol()['product']! as Map<String, dynamic>);
      // الإعدادات لم تصل ⇒ تُحفظ القاعدة فقط، ولا تعديل ولا إشعار بعد
      expect(n.applyProductRules(p), isEmpty);
      expect([for (final l in c.read(cartProvider)) l.qty], [19, 30, 2]);
      expect(c.read(cartProvider).first.rule, _rule);
      final cfg = await c.read(configProvider.future);
      final adjusted = n.normalizeAll(cfg.maxLineQty);
      expect([for (final l in c.read(cartProvider)) l.qty], [18, 18, 12]);
      expect(adjusted.length, 3); // إشعار واحد يضم الأسطر الثلاثة
    });

    test('الإعدادات أولاً ثم بيانات المنتج: النتيجة نفسها 18 و18 و12', () async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      final c = await _container(fake, cart);
      final n = c.read(cartProvider.notifier);
      final cfg = await c.read(configProvider.future);
      n.normalizeAll(cfg.maxLineQty);
      n.applyProductRules(ProductDetail.fromJson(_hindol()['product']! as Map<String, dynamic>));
      expect([for (final l in c.read(cartProvider)) l.qty], [18, 18, 12]);
      // وكل كمية مسموحة بالقاعدة وتحت السقف
      for (final l in c.read(cartProvider)) {
        expect(_rule.allows(l.qty) && l.qty <= 20, isTrue);
      }
    });

    testWidgets('في التطبيق: إشعار واحد «عُدّلت كمية … حسب قواعد البيع» بالقيمة النهائية', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _config(20)
        ..overrides['store/products/21'] = _hindol();
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/21', store: fake, prefs: {'cart.v1': jsonEncode([_line(31, 19)])});
      expect(_app(tester).read(cartProvider).single.qty, 18);
      expect(find.text('عُدّلت كمية «هندول أطفال» إلى 18 حسب قواعد البيع'), findsOneWidget);
      expect(find.textContaining('24'), findsNothing); // لا «رُفعت إلى 24» قبل «خُفّضت»
    });

    testWidgets('لا كمية مسموحة (السقف 10 < 12): يُترك السطر ويظهر خطأ السطر', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _config(10)
        ..overrides['store/cart/quote'] = {
          ...quote573Json,
          'lines': [
            {'product_id': 21, 'variant_id': 31, 'name': 'هندول أطفال', 'unit_price': 15, 'qty': 5, 'line_total': 75, 'max_qty': 100, 'error': null},
          ],
        };
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', store: fake, prefs: {
        'cart.v1': jsonEncode([{..._line(31, 5), 'min_qty': 12, 'qty_step': 6}]),
      });
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(_app(tester).read(cartProvider).single.qty, 5);
      expect(find.text('الكمية المتاحة أقل من أقل كمية للشراء لهذا الصنف'), findsOneWidget);
    });
  });

  group('3) التكبير غير الخطي (أندرويد 14)', () {
    testWidgets('ارتفاع البطاقة = (f − 1) × الأساس، حيث f = scale(14) / 14', (tester) async {
      late double extra;
      late double listExtent;
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(textScaler: _NonLinearScaler()),
        child: Builder(builder: (context) {
          extra = productCardTextExtra(context);
          listExtent = productListTileExtent(context);
          return const SizedBox();
        }),
      ));
      // f = 28 / 14 = 2 ⇒ 112، لا scale(112) − 112 = 33.6 (الحساب القديم الخاطئ)
      expect(extra, closeTo(kGridCardTextBase, 0.001));
      expect(listExtent, closeTo(128 + kListTileTextBase, 0.001));
    });

    testWidgets('بالخط العادي لا زيادة (الشكل كما كان)', (tester) async {
      late double extra;
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(),
        child: Builder(builder: (context) {
          extra = productCardTextExtra(context);
          return const SizedBox();
        }),
      ));
      expect(extra, 0);
    });
  });

  group('5) صفحة المنتج', () {
    testWidgets('لا كمية مسموحة داخل المخزون (الحد 12 والمتوفر 5): الزر معطّل ونص السبب', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _config(99)
        ..overrides['store/products/21'] = _hindol(stock: 5);
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/21', store: fake);
      await tester.tap(find.byKey(const Key('size-4')));
      await tester.pump();
      expect(find.text('المتوفر 5 فقط، وأقل كمية للشراء 12'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('add-to-cart'))).onPressed, isNull);
    });

    testWidgets('السطر بلغ أعلى كمية: «بلغت أعلى كمية لهذا الصنف» بدل «أُضيف»', (tester) async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/7', prefs: {
        'cart.v1': jsonEncode([_line(11, 3, pid: 7, maxQty: 3, name: 'حذاء رياضي', nameEn: 'Sport shoe')]),
      });
      await tester.tap(find.byTooltip('أسود'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('size-40')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('size-40')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('add-to-cart')));
      await tester.pump();
      expect(find.text('بلغت أعلى كمية لهذا الصنف'), findsOneWidget);
      expect(find.text('أُضيف المنتج إلى السلة'), findsNothing);
      expect(_app(tester).read(cartProvider).single.qty, 3);
    });
  });

  testWidgets('6) زر ✕ يحذف بالتأكيد نفسه', (tester) async {
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', prefs: {
      'cart.v1': jsonEncode([_line(11, 2, pid: 7, maxQty: 3, name: 'حذاء رياضي', nameEn: 'Sport shoe')]),
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('line-remove')));
    await tester.pumpAndSettle();
    expect(find.text('حذف «حذاء رياضي» من السلة؟'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(_app(tester).read(cartProvider), hasLength(1));
    await tester.tap(find.byKey(const Key('line-remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(_app(tester).read(cartProvider), isEmpty);
  });

  group('7) بنود صغيرة', () {
    test('max_qty: 99 المحفوظ في السلال القديمة ⇒ غير معروف', () {
      expect(CartLine.fromJson(_line(11, 2, maxQty: 99))!.maxQty, kDefaultMaxLineQty);
      expect(CartLine.fromJson(_line(11, 2, maxQty: 40))!.maxQty, 40);
    });

    test('min_qty ليست من مضاعفات qty_step ⇒ تُقرَّب لأعلى', () {
      expect(const QtyRule(min: 5, step: 6).min, 6);
      expect(const QtyRule(min: 13, step: 6).min, 18);
      expect(const QtyRule(min: 12, step: 6).min, 12);
      expect(const QtyRule(min: 5).min, 5);
    });

    testWidgets('نتائج store/products تحدّث قواعد السلة', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _config(99) // إعدادات الاختبار الافتراضية سقفها 10 < 12 (لا كمية مسموحة)
        ..overrides['store/products'] = {
          'ok': true,
          'products': [
            {'id': 21, 'name': 'هندول أطفال', 'name_en': 'Kids hindol', 'price': 15, 'min_qty': 12, 'qty_step': 6},
          ],
          'meta': {'page': 1, 'per_page': 20, 'total': 1, 'last_page': 1},
        };
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/products', store: fake, prefs: {'cart.v1': jsonEncode([_line(31, 2)])});
      expect(_app(tester).read(cartProvider).single.qty, 12);
      expect(find.text('عُدّلت كمية «هندول أطفال» إلى 12 حسب قواعد البيع'), findsOneWidget);
    });
  });
}
