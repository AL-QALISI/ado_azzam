// نماذج JSON: قراءة ردود العقد بأرقامها، والتسامح مع الحقول الناقصة، ومطابقة المتغير.
import 'package:abu_azzam/core/format.dart';
import 'package:abu_azzam/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';

void main() {
  test('StoreConfig من store/config', () {
    final c = StoreConfig.fromJson(Map<String, dynamic>.from(configJson['config']! as Map));
    expect(c.currency, 'ر.س');
    expect(c.appOrders, isTrue);
    expect(c.whatsappOrders, isTrue);
    expect(c.deliveryFee, 15);
    expect(c.freeOver, 500);
    expect(c.canOrder, isTrue);
    expect(c.maxLineQty, 10);
    expect(c.needsLocation, isFalse);
  });

  test('StoreConfig: حقول قديمة ناقصة ⇒ افتراضيات آمنة (خادم 283 قبل الإصلاحات)', () {
    final c = StoreConfig.fromJson({'currency': 'ر.ي', 'delivery': {'mode': 'existing'}});
    expect(c.canOrder, isTrue);
    expect(c.requireLogin, isFalse);
    expect(c.maxLineQty, 999); // غياب max_line_qty ⇒ 999 (قرار المنسّق)
    expect(c.needsLocation, isTrue);
  });

  test('HomeData: البانرات والصفوف وبطاقات المنتج', () {
    final h = HomeData.fromJson(homeJson);
    expect(h.banners.single.linkType, 'category');
    expect(h.banners.single.linkId, 3);
    expect(h.rows, hasLength(2));
    final shoe = h.rows.first.products.first;
    expect(shoe.price, 200);
    expect(shoe.comparePrice, 250);
    expect(shoe.discountPercent, 20);
    expect(shoe.brand?.nameEn, 'Local brand');
    expect(h.config?.deliveryFee, 15);
  });

  test('ProductDetail: المقاسات والألوان والمتغيرات ومطابقتها', () {
    final p = ProductDetail.fromJson(Map<String, dynamic>.from(productJson['product']! as Map));
    expect(p.sizes, ['40', '41']);
    expect(p.colors.map((c) => c.hex), ['#111111', '#FFFFFF']);
    expect(p.variants, hasLength(4));
    expect(p.match('40', 'أسود')?.id, 11);
    expect(p.match('41', 'أبيض')?.price, 220);
    expect(p.match('40', null), isNull, reason: 'اللون غير مختار');
    expect(p.sizeAvailable('40', 'أبيض'), isFalse, reason: 'الأبيض 40 نافد');
    expect(p.colorAvailable('أبيض', '41'), isTrue);
    expect(p.ratingBreakdown[5], 1);
    expect(p.reviews.single.name, 'س***');
  });

  test('ProductDetail: منتج بتركيبة واحدة بلا مقاس ولا لون ⇒ تُختار تلقائياً', () {
    final p = ProductDetail.fromJson({
      'id': 1,
      'name': 'سماعة',
      'price': 50,
      'variants': [
        {'id': 5, 'price': 50, 'available': true, 'max_qty': 9},
      ],
    });
    expect(p.match(null, null)?.id, 5);
  });

  test('Quote: مثال دليل التجربة 620 − 62 + 15 = 573 كما أرسله الخادم', () {
    final q = Quote.fromJson(quote573Json);
    expect(q.ok, isTrue);
    expect(q.subtotal, 620);
    expect(q.discount, 62);
    expect(q.deliveryFee, 15);
    expect(q.total, 573);
    expect(q.coupon?.code, 'WELCOME10');
    expect(q.lines.map((l) => l.lineTotal), [400, 220]);
    expect(q.vatIncluded, 74.74);
  });

  test('Quote: مشكلة قابلة للعرض (ok:false) بأخطاء السطر والكوبون', () {
    final q = Quote.fromJson({
      'ok': false,
      'errors': ['المتوفر من «حذاء رياضي» 1 فقط', 'الكوبون غير صالح'],
      'lines': [
        {'product_id': 7, 'variant_id': 14, 'name': 'حذاء رياضي', 'unit_price': 220, 'qty': 3, 'line_total': 660, 'max_qty': 1, 'error': 'المتوفر من «حذاء رياضي» 1 فقط'},
      ],
      'subtotal': 660,
      'discount': 0,
      'coupon': {'code': 'X', 'ok': false, 'error': 'الكوبون غير صالح'},
      'total': 675,
    });
    expect(q.ok, isFalse);
    expect(q.errors, hasLength(2));
    expect(q.lines.single.error, contains('1 فقط'));
    expect(q.coupon?.ok, isFalse);
    expect(q.coupon?.error, 'الكوبون غير صالح');
  });

  test('PlacedOrder و StoreOrder من store/order (والواتساب)', () {
    final o = PlacedOrder.fromJson(orderJson);
    expect(o.number, 1001);
    expect(o.token, hasLength(32));
    expect(o.order?.total, 455);
    expect(o.order?.items.single.qty, 2);
    expect(o.whatsappUrl, isNull);
    final w = PlacedOrder.fromJson({
      ...orderJson,
      'whatsapp': {'text': 'طلب جديد رقم #1002', 'url': 'https://wa.me/967777148413?text=x'},
    });
    expect(w.whatsappUrl, startsWith('https://wa.me/'));
  });

  test('Customer: المفضلة والعناوين وتحويلها ذهاباً وإياباً', () {
    final c = Customer.fromJson({
      'name': 'سالم',
      'phone': '0551112222',
      'phone_verified': true,
      'store_favorites': [7, 9],
      'addresses': [
        {'id': 4, 'label': 'المنزل', 'district': 'الصفا', 'details': 'شارع 10', 'lat': 21.5, 'lng': 39.2, 'default': true},
      ],
    });
    expect(c.storeFavorites, {7, 9});
    expect(c.addresses.single.summary, 'الصفا، شارع 10');
    final back = Customer.fromJson(c.toJson());
    expect(back.storeFavorites, {7, 9});
    expect(back.addresses.single.isDefault, isTrue);
  });

  test('القراءة متسامحة: أرقام كنصوص وحقول null لا تُسقط التطبيق', () {
    final p = ProductCard.fromJson({'id': '7', 'name': null, 'price': '19.5', 'in_stock': 1});
    expect(p.id, 7);
    expect(p.name, '');
    expect(p.price, 19.5);
    expect(p.inStock, isTrue);
  });

  test('config.country_code (العقد النهائي 283-fix2)', () {
    expect(StoreConfig.fromJson({'country_code': '967'}).countryCode, '967');
    expect(StoreConfig.fromJson({'country_code': '+00966'}).countryCode, '966');
    expect(StoreConfig.fromJson({}).countryCode, '');
  });

  test('intlPhone: تطبيع العرض مطابق لقاعدة الخادم', () {
    expect(intlPhone('0551234567', '966'), '+966551234567');
    expect(intlPhone('551234567', '966'), '+966551234567');
    expect(intlPhone('777123456', '967'), '+967777123456');
    expect(intlPhone('0777123456', '967'), '+967777123456');
    expect(intlPhone('967777123456', '967'), '+967777123456');
    expect(intlPhone('00967777123456', '966'), '+967777123456');
    expect(intlPhone('+44 7700 900123', '967'), '+447700900123');
    expect(intlPhone('٠٥٥١٢٣٤٥٦٧', '966'), '+966551234567');
    expect(intlPhone('123', '967'), isNull);
  });
}
