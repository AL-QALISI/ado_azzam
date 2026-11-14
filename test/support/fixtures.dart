// ردود وهمية مطابقة لعقد الخطوة 283 (docs/step-283-store-module.md في لارافيل)،
// بأرقام دليل التجربة: حذاء رياضي 200 (قبل الخصم 250)، الأبيض 41 بسعر 220،
// سلة 2×200 + 220 = 620، كوبون WELCOME10 ⇒ 62، توصيل 15 ⇒ الإجمالي 573.

const configJson = {
  'ok': true,
  'config': {
    'currency': 'ر.س',
    'app_orders': true,
    'whatsapp_orders': true,
    'pickup': false,
    'delivery': {'mode': 'fixed', 'fee': 15, 'free_over': 500},
    'reviews': true,
    'can_order': true,
    'require_login': false,
    'country_code': '966',
    'whatsapp': '966500000999',
    'max_line_qty': 10,
    'max_order_qty': 50,
    'vat_rate': 15,
    'prices_include_vat': true,
  },
};

const shoeCard = {
  'id': 7,
  'name': 'حذاء رياضي',
  'name_en': 'Sport shoe',
  'image': null,
  'price': 200,
  'compare_price': 250,
  'discount_percent': 20,
  'is_new': true,
  'is_best_seller': false,
  'rating': 4.5,
  'rating_count': 2,
  'in_stock': true,
  'category_id': 3,
  'brand': {'id': 1, 'name': 'ماركة محلية', 'name_en': 'Local brand'},
};

const bagCard = {
  'id': 9,
  'name': 'حقيبة يد',
  'name_en': 'Handbag',
  'image': null,
  'price': 120,
  'compare_price': null,
  'discount_percent': 0,
  'is_new': false,
  'is_best_seller': true,
  'rating': 0,
  'rating_count': 0,
  'in_stock': true,
  'category_id': 5,
  'brand': null,
};

final homeJson = {
  'ok': true,
  'banners': [
    {'id': 1, 'image': '', 'title': 'تخفيضات الموسم', 'title_en': 'Season sale', 'link': {'type': 'category', 'id': 3}},
  ],
  'rows': [
    {'id': 2, 'title': 'وصل حديثاً', 'title_en': 'New arrivals', 'type': 'new', 'ref_id': null, 'products': [shoeCard, bagCard]},
    {'id': 3, 'title': 'أحذية وحقائب', 'title_en': 'Shoes & bags', 'type': 'manual', 'ref_id': null, 'products': [bagCard]},
  ],
  'config': configJson['config'],
};

const categoriesJson = {
  'ok': true,
  'categories': [
    {
      'id': 1,
      'name': 'أحذية',
      'name_en': 'Shoes',
      'image': null,
      'parent_id': null,
      'children': [
        {'id': 3, 'name': 'أحذية رياضية', 'name_en': 'Sneakers', 'image': null, 'parent_id': 1, 'children': []},
      ],
    },
    {'id': 4, 'name': 'إلكترونيات', 'name_en': 'Electronics', 'image': null, 'parent_id': null, 'children': []},
  ],
};

const brandsJson = {
  'ok': true,
  'brands': [
    {'id': 1, 'name': 'ماركة محلية', 'name_en': 'Local brand', 'logo': null},
  ],
};

final productJson = {
  'ok': true,
  'product': {
    ...shoeCard,
    'description': 'حذاء مريح للمشي والجري',
    'description_en': 'A comfortable shoe for walking and running',
    'sku': 'SH-1',
    'images': <String>[],
    'category': {'id': 3, 'name': 'أحذية رياضية', 'name_en': 'Sneakers'},
    'sizes': ['40', '41'],
    'colors': [
      {'name': 'أسود', 'name_en': 'Black', 'hex': '#111111'},
      {'name': 'أبيض', 'name_en': 'White', 'hex': '#FFFFFF'},
    ],
    'variants': [
      {'id': 11, 'size': '40', 'color': 'أسود', 'color_en': 'Black', 'color_hex': '#111111', 'price': 200, 'compare_price': 250, 'available': true, 'max_qty': 3, 'sku': 'SH-40-BLK'},
      {'id': 12, 'size': '41', 'color': 'أسود', 'color_en': 'Black', 'color_hex': '#111111', 'price': 200, 'compare_price': 250, 'available': true, 'max_qty': 3, 'sku': 'SH-41-BLK'},
      {'id': 13, 'size': '40', 'color': 'أبيض', 'color_en': 'White', 'color_hex': '#FFFFFF', 'price': 200, 'compare_price': 250, 'available': false, 'max_qty': 0, 'sku': 'SH-40-WHT'},
      {'id': 14, 'size': '41', 'color': 'أبيض', 'color_en': 'White', 'color_hex': '#FFFFFF', 'price': 220, 'compare_price': 250, 'available': true, 'max_qty': 3, 'sku': 'SH-41-WHT'},
    ],
    'reviews': [
      {'id': 1, 'rating': 4, 'body': 'ممتاز', 'name': 'س***', 'at': '2026-11-14'},
    ],
    'rating_breakdown': {'5': 1, '4': 1, '3': 0, '2': 0, '1': 0},
  },
};

/// عرض السعر لدليل التجربة: (V1=11)×2 + (V2=14)×1 بالكوبون WELCOME10
const quote573Json = {
  'ok': true,
  'errors': [],
  'lines': [
    {'product_id': 7, 'variant_id': 11, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '40', 'color': 'أسود', 'color_en': 'Black', 'color_hex': '#111111', 'image': null, 'unit_price': 200, 'compare_price': 250, 'qty': 2, 'line_total': 400, 'max_qty': 3, 'error': null},
    {'product_id': 7, 'variant_id': 14, 'name': 'حذاء رياضي', 'name_en': 'Sport shoe', 'size': '41', 'color': 'أبيض', 'color_en': 'White', 'color_hex': '#FFFFFF', 'image': null, 'unit_price': 220, 'compare_price': 250, 'qty': 1, 'line_total': 220, 'max_qty': 3, 'error': null},
  ],
  'subtotal': 620,
  'discount': 62,
  'coupon': {'code': 'WELCOME10', 'ok': true, 'type': 'percent', 'value': 10, 'discount': 62},
  'type': 'delivery',
  'delivery_fee': 15,
  'free_delivery': false,
  'total': 573,
  'vat_rate': 15,
  'vat_included': 74.74,
  'currency': 'ر.س',
};

const orderJson = {
  'ok': true,
  'number': 1001,
  'token': '9f2c4b1a7d3e5f60a1b2c3d4e5f60718',
  'status': 'new',
  'order': {
    'number': 1001,
    'status': 'new',
    'status_label': 'جديد',
    'channel': 'app',
    'type': 'delivery',
    'subtotal': 440,
    'discount': 0,
    'coupon': null,
    'delivery_fee': 15,
    'total': 455,
    'address': 'جدة، الصفا، شارع 10',
    'note': null,
    'at': '2026-11-14 10:20',
    'items_count': 2,
    'items': [
      {'product_id': 7, 'variant_id': 14, 'name': 'حذاء رياضي', 'size': '41', 'color': 'أبيض', 'sku': 'SH-41-WHT', 'unit_price': 220, 'qty': 2, 'line_total': 440},
    ],
  },
};
