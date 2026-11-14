// سقف كمية السطر من store/config.max_line_qty (الافتراضي 999 بدل الحد الثابت 99)،
// وقصّ أي كمية أكبر منه في السلة المحفوظة مع إشعار.
import 'dart:convert';

import 'package:abu_azzam/app.dart';
import 'package:abu_azzam/data/models.dart';
import 'package:abu_azzam/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

Map<String, Object> _config(int? maxLine) {
  final c = Map<String, Object>.from(configJson['config']! as Map<String, Object>)..remove('max_line_qty');
  return {
    'ok': true,
    'config': {...c, 'max_order_qty': 5000, 'max_line_qty': ?maxLine},
  };
}

Map<String, Object?> _line({required int qty, int pid = 7, int vid = 11, int stock = 2000, int? min, int? step, String name = 'حذاء رياضي', String nameEn = 'Sport shoe'}) => {
      'product_id': pid,
      'variant_id': vid,
      'qty': qty,
      'name': name,
      'name_en': nameEn,
      'max_qty': stock,
      'min_qty': ?min,
      'qty_step': ?step,
    };

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(StoreApp)));

void main() {
  group('قراءة max_line_qty', () {
    test('غيابه ⇒ 999، وقيمة الخادم كما هي (حتى فوق 99)، والقيمة غير الصالحة ⇒ 999', () {
      expect(StoreConfig.fromJson(const {}).maxLineQty, 999);
      expect(kDefaultMaxLineQty, 999);
      expect(StoreConfig.fromJson(const {'max_line_qty': 10}).maxLineQty, 10);
      expect(StoreConfig.fromJson(const {'max_line_qty': 240}).maxLineQty, 240);
      expect(StoreConfig.fromJson(const {'max_line_qty': 0}).maxLineQty, 999);
      expect(StoreConfig.fromJson(const {'max_line_qty': 'abc'}).maxLineQty, 999);
    });

    test('السلة المحفوظة لم تعد تقصّ عند 99 وقت القراءة', () {
      expect(CartLine.fromJson(_line(qty: 150))!.qty, 150);
      expect(CartLine.fromJson(const {'product_id': 7, 'qty': 3, 'name': 'x'})!.maxQty, 999);
    });

    test('fitQty: السقف هو الأقل من المخزون وسقف السطر، مع الخطوة', () {
      expect(CartNotifier.fitQty(150, QtyRule.none, 0, 999), 150); // بلا مخزون معروف ⇒ سقف السطر وحده
      expect(CartNotifier.fitQty(1500, QtyRule.none, 0, 999), 999);
      expect(CartNotifier.fitQty(50, QtyRule.none, 2000, 20), 20);
      expect(CartNotifier.fitQty(50, const QtyRule(min: 12, step: 6), 2000, 20), 18);
      expect(CartNotifier.fitQty(50, const QtyRule(min: 12, step: 6), 5, 20), isNull); // لا كمية مسموحة داخل الحد
    });
  });

  group('قصّ السلة المحفوظة عند وصول الإعدادات', () {
    testWidgets('max_line_qty=20: سطر 30 ⇒ 20، وسطر 12/6 بكمية 48 ⇒ 18، مع إشعار', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      await pumpStoreApp(tester, lang: 'ar', store: fake, prefs: {
        'cart.v1': jsonEncode([
          _line(qty: 30),
          _line(qty: 48, pid: 21, vid: 31, min: 12, step: 6, name: 'هندول أطفال', nameEn: 'Kids hindol'),
          _line(qty: 5, vid: 14),
        ]),
      });
      final cart = _container(tester).read(cartProvider);
      expect([for (final l in cart) l.qty], [20, 18, 5]);
      expect(find.text('عُدّلت كمية «حذاء رياضي» إلى 20 حسب قواعد البيع\nعُدّلت كمية «هندول أطفال» إلى 18 حسب قواعد البيع'), findsOneWidget);
      // محفوظ أيضاً (لا يعود بعد إعادة الفتح)
      final saved = jsonDecode(_container(tester).read(prefsProvider).getString('cart.v1')!) as List;
      expect([for (final x in saved) (x as Map)['qty']], [20, 18, 5]);
    });

    testWidgets('بالإنجليزية: نص الإشعار مترجم', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      await pumpStoreApp(tester, lang: 'en', store: fake, prefs: {'cart.v1': jsonEncode([_line(qty: 30)])});
      expect(find.text('Quantity of "Sport shoe" adjusted to 20 per the sales rules'), findsOneWidget);
    });

    testWidgets('غياب max_line_qty ⇒ 999: سطر 150 يبقى، وسطر 1200 ⇒ 999', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _config(null);
      await pumpStoreApp(tester, lang: 'ar', store: fake, prefs: {
        'cart.v1': jsonEncode([_line(qty: 150), _line(qty: 1200, vid: 14)]),
      });
      expect([for (final l in _container(tester).read(cartProvider)) l.qty], [150, 999]);
    });

    testWidgets('لا شيء فوق السقف ⇒ لا تغيير ولا إشعار', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      await pumpStoreApp(tester, lang: 'ar', store: fake, prefs: {'cart.v1': jsonEncode([_line(qty: 20)])});
      expect(_container(tester).read(cartProvider).single.qty, 20);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('السلة: زر الزيادة يتوقف عند سقف السطر', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _config(20);
      fake.overrides['store/cart/quote'] = {...quote573Json, 'lines': [{...(quote573Json['lines']! as List).first as Map<String, Object?>, 'qty': 20, 'max_qty': 2000}]};
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart', store: fake, prefs: {'cart.v1': jsonEncode([_line(qty: 19)])});
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('qty-plus')));
      await tester.pump();
      expect(_container(tester).read(cartProvider).single.qty, 20);
      expect(tester.widget<IconButton>(find.byKey(const Key('qty-plus'))).onPressed, isNull);
      await tester.pump(const Duration(milliseconds: 400)); // انتهاء تأخير عرض السعر بعد التغيير
      await tester.pumpAndSettle();
    });
  });
}
