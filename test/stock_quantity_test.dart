import 'package:abu_azzam/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

void main() {
  for (final lang in ['ar', 'en']) {
    testWidgets('product reload updates warehouse balance ($lang)', (tester) async {
      final fake = FakeStore();
      void respond(num balance) {
        fake.overrides['store/products/7'] = {
          ...productJson,
          'product': {
            ...Map<String, dynamic>.from(productJson['product'] as Map),
            'balance': balance,
            'stock_unit': 'kg',
          },
        };
      }

      respond(12.375);
      await pumpStoreApp(tester, store: fake, lang: lang, initialLocation: '/product/7');
      final label = lang == 'ar' ? 'المخزون' : 'In stock';
      expect(find.text('$label: 12.375 kg'), findsOneWidget);
      respond(0);
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(find.text('$label: 0 kg'), findsOneWidget);
      expect(find.text('$label: 12.375 kg'), findsNothing);
    });
  }

  test('optional warehouse quantity stays independent of variant stock', () {
    expect(ProductCard.fromJson({}).balance, isNull);
    for (final v in [null, 'bad', 'NaN', -1]) {
      expect(ProductCard.fromJson({'balance': v}).balance, isNull);
    }
    expect(ProductCard.fromJson({'balance': 0}).balance, 0);
    final card = ProductCard.fromJson({'balance': '12.375', 'stock_unit': 'kg', 'in_stock': false});
    expect(card.balance, 12.375);
    expect(card.stockUnit, 'kg');
    expect(card.inStock, isFalse);
  });
}
