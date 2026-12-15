import 'package:abu_azzam/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
