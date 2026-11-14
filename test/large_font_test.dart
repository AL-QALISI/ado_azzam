// خط الجوال 200% (textScaleFactor = 2): الشاشات الأساسية الخمس بالعربية والإنجليزية بلا أي خطأ overflow.
// أي RenderFlex overflow يُسجَّل خطأً في FlutterError فيُفشل الاختبار تلقائياً؛ هنا نجمعها كلها
// ونطبعها بمواضعها كي تكون رسالة الفشل مفيدة.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _cart = [
  {'product_id': 7, 'variant_id': 11, 'qty': 2, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '40', 'color': 'أسود', 'color_en': 'Black', 'color_hex': '#111111', 'max_qty': 3},
  {'product_id': 7, 'variant_id': 14, 'qty': 1, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '41', 'color': 'أبيض', 'color_en': 'White', 'color_hex': '#FFFFFF', 'max_qty': 3},
];

/// يشغّل [body] ويجمع أخطاء التخطيط (overflow) بدل التوقف عند أولها
Future<List<String>> _collectOverflows(Future<void> Function() body) async {
  final found = <String>[];
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    final s = d.toString();
    if (s.contains('overflowed')) {
      final where = RegExp(r'file:///\S*/(lib/\S+:\d+:\d+)').firstMatch(s)?.group(1) ?? '?';
      final by = RegExp(r'overflowed by ([\d.]+ pixels on the \w+)').firstMatch(s)?.group(1) ?? '';
      found.add('$where ($by)');
    } else {
      prev?.call(d);
    }
  };
  try {
    await body();
  } finally {
    FlutterError.onError = prev;
  }
  return found;
}

Future<void> _scrollThrough(WidgetTester tester) async {
  // كل الشاشة: التمرير حتى النهاية يبني العناصر السفلية أيضاً
  final scrollables = find.byType(Scrollable);
  for (var i = 0; i < 12; i++) {
    final vertical = scrollables.evaluate().map((e) => e.widget as Scrollable).where((s) => s.axisDirection == AxisDirection.down).toList();
    if (vertical.isEmpty) break;
    await tester.drag(find.byWidget(vertical.first), const Offset(0, -500), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

void main() {
  const screens = {
    'الرئيسية': '/home',
    'المنتج': '/product/7',
    'السلة': '/cart',
    'إتمام الطلب': '/checkout',
    'الحساب': '/account',
  };
  for (final lang in ['ar', 'en']) {
    for (final e in screens.entries) {
      testWidgets('خط 200% — ${e.key} ($lang) بلا overflow', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final errors = await _collectOverflows(() async {
          await pumpStoreApp(tester, lang: lang, initialLocation: e.value, prefs: {'cart.v1': jsonEncode(_cart)});
          await tester.pump(const Duration(milliseconds: 400)); // عرض السعر بعد التأخير القصير
          await tester.pumpAndSettle();
          await _scrollThrough(tester);
        });
        debugPrint(errors.isEmpty ? '' : 'OVERFLOW ${e.key} $lang: ${errors.toSet().join(' | ')}');
        expect(errors.toSet(), isEmpty);
      });
    }
  }

  testWidgets('خط 200% — المنتج بعد اختيار المقاس واللون (السعر والعداد والزر)', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final errors = await _collectOverflows(() async {
      await pumpStoreApp(tester, lang: 'ar', initialLocation: '/product/7');
      await tester.tap(find.byTooltip('أسود'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('size-40')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('size-40')));
      await tester.pumpAndSettle();
    });
    expect(errors.toSet(), isEmpty);
  });
}
