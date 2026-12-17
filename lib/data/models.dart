// =====================================================================
// نماذج ردود واجهة المتجر (عقد الخطوة 283: docs/step-283-store-module.md في لارافيل).
// القراءة متسامحة: حقل ناقص أو بنوع مختلف لا يُسقط التطبيق (قيمة افتراضية آمنة).
// المبالغ للعرض فقط كما أرسلها الخادم — التطبيق لا يجمع ولا يضرب أي سعر.
// =====================================================================
import 'dart:ui' show Color;

int _i(dynamic v, [int d = 0]) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? d);
int? _iN(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double _d(dynamic v, [double d = 0]) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? d);
double? _dN(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String _s(dynamic v, [String d = '']) => v == null ? d : '$v';
String? _sN(dynamic v) => (v == null || '$v'.trim().isEmpty) ? null : '$v';
bool _b(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => v is List ? [for (final x in v) if (x is Map) Map<String, dynamic>.from(x)] : const [];

/// عدد صحيح ≥ 1 (min_qty / qty_step): غياب الحقل أو قيمة غير صالحة ⇒ 1
int _qty1(dynamic v) {
  final n = _i(v, 1);
  return n < 1 ? 1 : n;
}

/// مثل _qty1 لكن null إن غاب الحقل (حقول المتغيّر: غيابها ⇒ قاعدة المنتج)
int? _qty1N(dynamic v) => v == null ? null : _qty1(v);

/// قاعدة كمية الشراء لصنف/متغيّر: أقل كمية [min] ثم بخطوة [step] (min، min+step، min+2·step…).
/// القيمة الافتراضية (1، 1) هي السلوك القديم: من قطعة واحدة بخطوة 1.
/// للعرض وتحسين التجربة فقط — الخادم هو الحكم ويرفض الكمية المخالفة في cart/quote و order.
class QtyRule {
  final int min;
  final int step;
  /// [min] ليست من مضاعفات [step] ⇒ تُقرَّب لأعلى إلى أقرب مضاعف (الحد 5 والخطوة 6 ⇒ 6).
  /// الخادم يمنع ذلك أصلاً؛ هذا احتياط كي لا يعرض التطبيق كميات مثل 5، 11، 17.
  const QtyRule({int min = 1, int step = 1})
      : step = step < 1 ? 1 : step,
        min = step <= 1 ? (min < 1 ? 1 : min) : (((min < 1 ? 1 : min) + step - 1) ~/ step) * step;

  static const none = QtyRule();

  bool get isDefault => min == 1 && step == 1;

  /// هل الكمية مسموحة؟
  bool allows(int q) => q >= min && (q - min) % step == 0;

  /// أقرب كمية مسموحة لا تقل عن [q] (تحت الحد ⇒ الحد نفسه)
  int normalize(int q) {
    if (q <= min) return min;
    final k = (q - min + step - 1) ~/ step;
    return min + k * step;
  }

  /// الكمية التالية بعد [q]
  int next(int q) {
    final n = normalize(q);
    return n > q ? n : n + step;
  }

  /// الكمية السابقة قبل [q] (لا تنزل تحت الحد)
  int prev(int q) {
    if (q <= min) return min;
    return min + ((q - 1 - min) ~/ step) * step;
  }

  /// أكبر كمية مسموحة لا تتجاوز [cap]؛ null إن كان السقف أقل من الحد
  int? maxWithin(int cap) => cap < min ? null : min + ((cap - min) ~/ step) * step;

  @override
  bool operator ==(Object other) => other is QtyRule && other.min == min && other.step == step;
  @override
  int get hashCode => Object.hash(min, step);
  @override
  String toString() => 'QtyRule($min, $step)';
}

/// سقف كمية السطر الواحد إن لم يرسل الخادم max_line_qty (قرار المنسّق: 999)
const int kDefaultMaxLineQty = 999;

/// إعدادات المتجر العامة (store/config) — يضبطها صاحب المتجر من اللوحة
class StoreConfig {
  final String currency;
  final bool appOrders;
  final bool whatsappOrders;
  final bool pickup;
  final String deliveryMode; // fixed | existing
  final double deliveryFee;
  final double freeOver;
  final bool reviews;
  final bool canOrder; // false ⇒ عرض فقط (منشأة مسجّلة ضريبياً حتى ربط الفوترة)
  final bool requireLogin;
  final int maxLineQty;
  final int maxOrderQty;
  final double vatRate;
  /// رمز الدولة الفعّال لحقل الجوال (مثل 966 أو 967) — الخادم يطبّع المحلي بنفسه أيضاً
  final String countryCode;
  final String phoneCountries;

  String get phoneKeys => switch (phoneCountries) {
    'legacy' => '+$countryCode',
    'ye' => '+967',
    'sa' => '+966',
    _ => '+966 / +967',
  };
  /// رقم واتساب المتجر الدولي (أرقام فقط) من «إعدادات المتجر» — فارغ ⇒ لا زر واتساب
  final String whatsapp;
  /// ألوان شارات بطاقة المنتج وشكل كل شارة (badges) — يضبطها صاحب المتجر من اللوحة
  final StoreBadges badges;
  /// نمط البيع للعرض فقط: retail | wholesale | both (غيابه أو قيمة غير معروفة ⇒ retail)
  final String saleMode;

  const StoreConfig({
    this.currency = '',
    this.appOrders = true,
    this.whatsappOrders = false,
    this.pickup = false,
    this.deliveryMode = 'fixed',
    this.deliveryFee = 0,
    this.freeOver = 0,
    this.reviews = true,
    this.canOrder = true,
    this.requireLogin = false,
    this.maxLineQty = kDefaultMaxLineQty,
    this.maxOrderQty = 500,
    this.vatRate = 0,
    this.countryCode = '',
    this.phoneCountries = 'both',
    this.whatsapp = '',
    this.badges = StoreBadges.defaults,
    this.saleMode = 'retail',
  });

  /// «البيع بالجملة فقط» ⇒ شريط صغير في الرئيسية وصفحة المنتج
  bool get wholesaleOnly => saleMode == 'wholesale';

  /// التوصيل بالنطاقات القائمة يحتاج موقع العميل (lat/lng)
  bool get needsLocation => deliveryMode == 'existing';

  factory StoreConfig.fromJson(Map<String, dynamic> j) {
    final del = _m(j['delivery']);
    return StoreConfig(
      currency: _s(j['currency']),
      appOrders: j.containsKey('app_orders') ? _b(j['app_orders']) : true,
      whatsappOrders: _b(j['whatsapp_orders']),
      pickup: _b(j['pickup']),
      deliveryMode: _s(del['mode'], 'fixed'),
      deliveryFee: _d(del['fee']),
      freeOver: _d(del['free_over']),
      reviews: j.containsKey('reviews') ? _b(j['reviews']) : true,
      canOrder: j.containsKey('can_order') ? _b(j['can_order']) : true,
      requireLogin: _b(j['require_login']),
      // غيابه أو قيمة غير صالحة (≤ 0) ⇒ 999. لا سقف ثابت في التطبيق: الخادم يحدده
      maxLineQty: switch (_i(j['max_line_qty'], kDefaultMaxLineQty)) { final n when n >= 1 => n, _ => kDefaultMaxLineQty },
      maxOrderQty: _i(j['max_order_qty'], 500),
      vatRate: _d(j['vat_rate']),
      whatsapp: _s(j['whatsapp'] ?? j['whatsapp_number']).replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), ''),
      phoneCountries: _s(j['phone_countries'], 'both'),
      countryCode: _s(j['country_code']).replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), ''),
      badges: StoreBadges.fromJson(j['badges']),
      saleMode: switch (_s(j['sale_mode']).trim().toLowerCase()) {
        'wholesale' => 'wholesale',
        'both' => 'both',
        _ => 'retail',
      },
    );
  }
}

/// شكل الشارة: شريط مائل في زاوية البطاقة، أو شارة صغيرة مستديرة
enum BadgeShape { ribbon, pill }

/// لون شارة واحدة (خلفية + نص) وشكلها
class BadgeLook {
  final Color bg;
  final Color fg;
  final BadgeShape style;
  const BadgeLook({required this.bg, required this.fg, this.style = BadgeShape.pill});

  /// كل حقل يُقرأ وحده: لون غير صالح أو شكل غير معروف ⇒ الافتراضي لذلك الحقل فقط
  factory BadgeLook.fromJson(dynamic v, BadgeLook d) {
    final j = _m(v);
    return BadgeLook(
      bg: parseHexColor(j['bg']) ?? d.bg,
      fg: parseHexColor(j['fg']) ?? d.fg,
      style: switch (_s(j['style']).trim().toLowerCase()) {
        'ribbon' => BadgeShape.ribbon,
        'pill' => BadgeShape.pill,
        _ => d.style,
      },
    );
  }
}

/// شارات بطاقة المنتج من store/config.badges: «جديد» و«خصم» و«الأكثر مبيعاً»
class StoreBadges {
  final BadgeLook newBadge;
  final BadgeLook discount;
  final BadgeLook best;
  const StoreBadges({required this.newBadge, required this.discount, required this.best});

  /// القيم الافتراضية إن غاب الحقل من الخادم (عقد لارافيل)
  static const defaults = StoreBadges(
    newBadge: BadgeLook(bg: Color(0xFFD32F2F), fg: Color(0xFFFFFFFF), style: BadgeShape.ribbon),
    discount: BadgeLook(bg: Color(0xFFF6C453), fg: Color(0xFF1F3A56)),
    best: BadgeLook(bg: Color(0xFFBFE3D0), fg: Color(0xFF1F3A56)),
  );

  factory StoreBadges.fromJson(dynamic v) {
    final j = _m(v);
    if (j.isEmpty) return defaults;
    return StoreBadges(
      newBadge: BadgeLook.fromJson(j['new'], defaults.newBadge),
      discount: BadgeLook.fromJson(j['discount'], defaults.discount),
      best: BadgeLook.fromJson(j['best'], defaults.best),
    );
  }
}

/// لون من نص سداسي: #RGB أو #RRGGBB أو #AARRGGBB (الـ# اختيارية). غير ذلك ⇒ null
Color? parseHexColor(dynamic v) {
  if (v is! String) return null;
  var h = v.trim();
  if (h.startsWith('#')) h = h.substring(1);
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(h)) return null;
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  return Color(int.parse(h, radix: 16));
}

class BrandRef {
  final int id;
  final String name;
  final String? nameEn;
  final String? logo;
  const BrandRef({required this.id, required this.name, this.nameEn, this.logo});
  factory BrandRef.fromJson(Map<String, dynamic> j) =>
      BrandRef(id: _i(j['id']), name: _s(j['name']), nameEn: _sN(j['name_en']), logo: _sN(j['logo']));
}

/// بطاقة المنتج (في home/products/favorites)
class ProductCard {
  final int id;
  final String name;
  final String? nameEn;
  final String? image;
  final double price; // «من» = أقل سعر تركيبة فعّالة
  final double? comparePrice;
  final int discountPercent;
  final bool isNew;
  final bool isBestSeller;
  final double rating;
  final int ratingCount;
  final bool inStock;
  final double? balance;
  final String? stockUnit;
  final int? categoryId;
  final BrandRef? brand;
  /// أقل كمية للشراء وخطوتها على مستوى المنتج (غيابهما ⇒ 1)
  final int minQty;
  final int qtyStep;

  const ProductCard({
    required this.id,
    required this.name,
    this.nameEn,
    this.image,
    required this.price,
    this.comparePrice,
    this.discountPercent = 0,
    this.isNew = false,
    this.isBestSeller = false,
    this.rating = 0,
    this.ratingCount = 0,
    this.inStock = true,
    this.balance,
    this.stockUnit,
    this.categoryId,
    this.brand,
    this.minQty = 1,
    this.qtyStep = 1,
  });

  QtyRule get qtyRule => QtyRule(min: minQty, step: qtyStep);

  static double? _stockBalance(dynamic value) {
    final n = _dN(value);
    return n != null && n.isFinite && n >= 0 ? n : null;
  }

  factory ProductCard.fromJson(Map<String, dynamic> j) => ProductCard(
        id: _i(j['id']),
        name: _s(j['name']),
        nameEn: _sN(j['name_en']),
        image: _sN(j['image']),
        price: _d(j['price']),
        comparePrice: _dN(j['compare_price']),
        discountPercent: _i(j['discount_percent']),
        isNew: _b(j['is_new']),
        isBestSeller: _b(j['is_best_seller']),
        rating: _d(j['rating']),
        ratingCount: _i(j['rating_count']),
        balance: _stockBalance(j['balance']),
        stockUnit: _sN(j['stock_unit']),
        inStock: j.containsKey('in_stock') ? _b(j['in_stock']) : true,
        categoryId: _iN(j['category_id']),
        brand: j['brand'] is Map ? BrandRef.fromJson(_m(j['brand'])) : null,
        minQty: _qty1(j['min_qty']),
        qtyStep: _qty1(j['qty_step']),
      );
}

class StoreBanner {
  final int id;
  final String image;
  final String? title;
  final String? titleEn;
  final String linkType; // none | category | brand | product
  final int? linkId;
  const StoreBanner({required this.id, required this.image, this.title, this.titleEn, this.linkType = 'none', this.linkId});
  factory StoreBanner.fromJson(Map<String, dynamic> j) {
    final link = _m(j['link']);
    return StoreBanner(
      id: _i(j['id']),
      image: _s(j['image']),
      title: _sN(j['title']),
      titleEn: _sN(j['title_en']),
      linkType: _s(link['type'], 'none'),
      linkId: _iN(link['id']),
    );
  }
}

class HomeRow {
  final int id;
  final String title;
  final String? titleEn;
  final String type; // new | best | category | brand | manual
  final int? refId;
  final List<ProductCard> products;
  const HomeRow({required this.id, required this.title, this.titleEn, required this.type, this.refId, required this.products});
  factory HomeRow.fromJson(Map<String, dynamic> j) => HomeRow(
        id: _i(j['id']),
        title: _s(j['title']),
        titleEn: _sN(j['title_en']),
        type: _s(j['type']),
        refId: _iN(j['ref_id']),
        products: [for (final p in _l(j['products'])) ProductCard.fromJson(p)],
      );
}

class HomeData {
  final List<StoreBanner> banners;
  final List<HomeRow> rows;
  final StoreConfig? config;
  const HomeData({required this.banners, required this.rows, this.config});
  bool get isEmpty => banners.isEmpty && rows.isEmpty;
  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        banners: [for (final b in _l(j['banners'])) StoreBanner.fromJson(b)],
        rows: [for (final r in _l(j['rows'])) HomeRow.fromJson(r)],
        config: j['config'] is Map ? StoreConfig.fromJson(_m(j['config'])) : null,
      );
}

class StoreCategory {
  final int id;
  final String name;
  final String? nameEn;
  final String? image;
  final int? parentId;
  final List<StoreCategory> children;
  const StoreCategory({required this.id, required this.name, this.nameEn, this.image, this.parentId, this.children = const []});
  factory StoreCategory.fromJson(Map<String, dynamic> j) => StoreCategory(
        id: _i(j['id']),
        name: _s(j['name']),
        nameEn: _sN(j['name_en']),
        image: _sN(j['image']),
        parentId: _iN(j['parent_id']),
        children: [for (final c in _l(j['children'])) StoreCategory.fromJson(c)],
      );
}

class PageMeta {
  final int page;
  final int perPage;
  final int total;
  final int lastPage;
  const PageMeta({this.page = 1, this.perPage = 20, this.total = 0, this.lastPage = 1});
  bool get hasMore => page < lastPage;
  factory PageMeta.fromJson(Map<String, dynamic> j) =>
      PageMeta(page: _i(j['page'], 1), perPage: _i(j['per_page'], 20), total: _i(j['total']), lastPage: _i(j['last_page'], 1));
}

class ProductsPage {
  final List<ProductCard> products;
  final PageMeta meta;
  const ProductsPage(this.products, this.meta);
  factory ProductsPage.fromJson(Map<String, dynamic> j) =>
      ProductsPage([for (final p in _l(j['products'])) ProductCard.fromJson(p)], PageMeta.fromJson(_m(j['meta'])));
}

class ColorOption {
  final String name;
  final String? nameEn;
  final String? hex;
  const ColorOption({required this.name, this.nameEn, this.hex});
  factory ColorOption.fromJson(Map<String, dynamic> j) => ColorOption(name: _s(j['name']), nameEn: _sN(j['name_en']), hex: _sN(j['hex']));
}

class Variant {
  final int id;
  final String? size;
  final String? color;
  final String? colorEn;
  final String? colorHex;
  final double price;
  final double? comparePrice;
  final bool available;
  final int maxQty;
  final String? sku;
  /// قاعدة كمية خاصة بالمتغيّر إن أرسلها الخادم (null ⇒ قاعدة المنتج)
  final int? minQty;
  final int? qtyStep;
  const Variant({
    required this.id,
    this.size,
    this.color,
    this.colorEn,
    this.colorHex,
    required this.price,
    this.comparePrice,
    this.available = true,
    this.maxQty = 0,
    this.sku,
    this.minQty,
    this.qtyStep,
  });
  factory Variant.fromJson(Map<String, dynamic> j) => Variant(
        id: _i(j['id']),
        size: _sN(j['size']),
        color: _sN(j['color']),
        colorEn: _sN(j['color_en']),
        colorHex: _sN(j['color_hex']),
        price: _d(j['price']),
        comparePrice: _dN(j['compare_price']),
        available: _b(j['available']),
        maxQty: _i(j['max_qty']),
        sku: _sN(j['sku']),
        minQty: _qty1N(j['min_qty']),
        qtyStep: _qty1N(j['qty_step']),
      );
}

class Review {
  final int id;
  final int rating;
  final String? body;
  final String? name;
  final String? at;
  const Review({required this.id, required this.rating, this.body, this.name, this.at});
  factory Review.fromJson(Map<String, dynamic> j) =>
      Review(id: _i(j['id']), rating: _i(j['rating']), body: _sN(j['body']), name: _sN(j['name']), at: _sN(j['at']));
}

class ProductDetail {
  final ProductCard card;
  final String? description;
  final String? descriptionEn;
  final String? sku;
  final List<String> images;
  final int? categoryId;
  final String? categoryName;
  final String? categoryNameEn;
  final List<String> sizes;
  final List<ColorOption> colors;
  final List<Variant> variants;
  final List<Review> reviews;
  final Map<int, int> ratingBreakdown;

  const ProductDetail({
    required this.card,
    this.description,
    this.descriptionEn,
    this.sku,
    this.images = const [],
    this.categoryId,
    this.categoryName,
    this.categoryNameEn,
    this.sizes = const [],
    this.colors = const [],
    this.variants = const [],
    this.reviews = const [],
    this.ratingBreakdown = const {},
  });

  int get id => card.id;

  /// قاعدة الكمية: حقول المتغيّر إن أُرسلت، وإلا حقول المنتج (كل حقل وحده)
  QtyRule ruleFor(Variant? v) => QtyRule(min: v?.minQty ?? card.minQty, step: v?.qtyStep ?? card.qtyStep);

  /// قاعدة متغيّر بمعرّفه (null أو غير موجود ⇒ قاعدة المنتج)
  QtyRule ruleForId(int? variantId) => ruleFor(variantId == null ? null : variants.where((v) => v.id == variantId).firstOrNull);

  /// هل للمتغيّر قاعدة خاصة به؟
  bool variantHasRule(int? variantId) {
    final v = variantId == null ? null : variants.where((x) => x.id == variantId).firstOrNull;
    return v != null && (v.minQty != null || v.qtyStep != null);
  }

  /// الصور للعرض: قائمة الصور، وإلا صورة البطاقة
  List<String> get gallery => images.isNotEmpty ? images : [if (card.image != null) card.image!];

  /// المتغير المطابق للمقاس واللون المختارين (null إن لم يكتمل الاختيار)
  Variant? match(String? size, String? color) {
    if (variants.isEmpty) return null;
    if (variants.length == 1 && sizes.isEmpty && colors.isEmpty) return variants.first;
    if (sizes.isNotEmpty && size == null) return null;
    if (colors.isNotEmpty && color == null) return null;
    for (final v in variants) {
      final okSize = sizes.isEmpty || v.size == size;
      final okColor = colors.isEmpty || v.color == color;
      if (okSize && okColor) return v;
    }
    return null;
  }

  /// هل توجد تركيبة متوفرة بهذا المقاس (مع اللون المختار إن وُجد)؟
  bool sizeAvailable(String size, String? color) =>
      variants.any((v) => v.size == size && (color == null || v.color == color) && v.available);

  bool colorAvailable(String color, String? size) =>
      variants.any((v) => v.color == color && (size == null || v.size == size) && v.available);

  factory ProductDetail.fromJson(Map<String, dynamic> j) {
    final cat = _m(j['category']);
    final rb = _m(j['rating_breakdown']);
    return ProductDetail(
      card: ProductCard.fromJson(j),
      description: _sN(j['description']),
      descriptionEn: _sN(j['description_en']),
      sku: _sN(j['sku']),
      images: [for (final x in (j['images'] is List ? j['images'] as List : const [])) if (x != null && '$x'.isNotEmpty) '$x'],
      categoryId: cat.isEmpty ? null : _iN(cat['id']),
      categoryName: cat.isEmpty ? null : _sN(cat['name']),
      categoryNameEn: cat.isEmpty ? null : _sN(cat['name_en']),
      sizes: [for (final x in (j['sizes'] is List ? j['sizes'] as List : const [])) if (x != null && '$x'.isNotEmpty) '$x'],
      colors: [for (final c in _l(j['colors'])) ColorOption.fromJson(c)],
      variants: [for (final v in _l(j['variants'])) Variant.fromJson(v)],
      reviews: [for (final r in _l(j['reviews'])) Review.fromJson(r)],
      ratingBreakdown: {for (final e in rb.entries) _i(e.key): _i(e.value)},
    );
  }
}

/// سطر في عرض السعر من الخادم
class QuoteLine {
  final int productId;
  final int? variantId;
  final String name;
  final String? nameEn;
  final String? size;
  final String? color;
  final String? colorEn;
  final String? colorHex;
  final String? image;
  final double unitPrice;
  final double? comparePrice;
  final int qty;
  final double lineTotal;
  final int maxQty;
  final String? error;
  /// قاعدة الكمية إن أرسلها الخادم في عرض السعر (اختياري) — null ⇒ لا تحديث للقاعدة
  final int? minQty;
  final int? qtyStep;
  const QuoteLine({
    required this.productId,
    this.variantId,
    required this.name,
    this.nameEn,
    this.size,
    this.color,
    this.colorEn,
    this.colorHex,
    this.image,
    required this.unitPrice,
    this.comparePrice,
    required this.qty,
    required this.lineTotal,
    this.maxQty = 0,
    this.error,
    this.minQty,
    this.qtyStep,
  });

  QtyRule? get qtyRule => (minQty == null && qtyStep == null) ? null : QtyRule(min: minQty ?? 1, step: qtyStep ?? 1);

  factory QuoteLine.fromJson(Map<String, dynamic> j) => QuoteLine(
        productId: _i(j['product_id']),
        variantId: _iN(j['variant_id']),
        name: _s(j['name']),
        nameEn: _sN(j['name_en']),
        size: _sN(j['size']),
        color: _sN(j['color']),
        colorEn: _sN(j['color_en']),
        colorHex: _sN(j['color_hex']),
        image: _sN(j['image']),
        unitPrice: _d(j['unit_price']),
        comparePrice: _dN(j['compare_price']),
        qty: _i(j['qty'], 1),
        lineTotal: _d(j['line_total']),
        maxQty: _i(j['max_qty']),
        error: _sN(j['error']),
        minQty: _qty1N(j['min_qty']),
        qtyStep: _qty1N(j['qty_step']),
      );
}

class CouponInfo {
  final String code;
  final bool ok;
  final String? type;
  final double? value;
  final double discount;
  final String? error;
  const CouponInfo({required this.code, required this.ok, this.type, this.value, this.discount = 0, this.error});
  factory CouponInfo.fromJson(Map<String, dynamic> j) => CouponInfo(
        code: _s(j['code']),
        ok: _b(j['ok']),
        type: _sN(j['type']),
        value: _dN(j['value']),
        discount: _d(j['discount']),
        error: _sN(j['error']),
      );
}

/// عرض السعر (store/cart/quote) — كل الأرقام من الخادم
class Quote {
  final bool ok;
  final List<String> errors;
  final List<QuoteLine> lines;
  final double subtotal;
  final double discount;
  final CouponInfo? coupon;
  final String type;
  final double deliveryFee;
  final bool freeDelivery;
  final double total;
  final double vatRate;
  final double vatIncluded;
  final String currency;
  /// الخادم صرّح بأن موقع التوصيل مطلوب (حقل need_location — إن أُرسل)
  final bool needLocationFlag;

  const Quote({
    required this.ok,
    this.errors = const [],
    this.lines = const [],
    this.subtotal = 0,
    this.discount = 0,
    this.coupon,
    this.type = 'delivery',
    this.deliveryFee = 0,
    this.freeDelivery = false,
    this.total = 0,
    this.vatRate = 0,
    this.vatIncluded = 0,
    this.currency = '',
    this.needLocationFlag = false,
  });

  /// هل المانع الوحيد هو «حدّد موقع التوصيل»؟ (وضع «التوصيل القائم» بلا إحداثيات)
  /// يعتمد need_location إن أرسله الخادم، وإلا يستنتجه: خطأ واحد عام بلا خطأ سطر ولا كوبون، والموقع غير محدد.
  bool needsLocation({required bool modeNeedsLocation, required bool hasLocation}) {
    if (needLocationFlag) return true;
    if (ok || hasLocation || !modeNeedsLocation || type != 'delivery') return false;
    final lineErr = lines.any((l) => l.error != null);
    final couponErr = coupon != null && !coupon!.ok;
    return !lineErr && !couponErr && errors.length == 1;
  }

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
        ok: _b(j['ok']),
        errors: [for (final e in (j['errors'] is List ? j['errors'] as List : const [])) '$e'],
        lines: [for (final l in _l(j['lines'])) QuoteLine.fromJson(l)],
        subtotal: _d(j['subtotal']),
        discount: _d(j['discount']),
        coupon: j['coupon'] is Map ? CouponInfo.fromJson(_m(j['coupon'])) : null,
        type: _s(j['type'], 'delivery'),
        deliveryFee: _d(j['delivery_fee']),
        freeDelivery: _b(j['free_delivery']),
        total: _d(j['total']),
        vatRate: _d(j['vat_rate']),
        vatIncluded: _d(j['vat_included']),
        currency: _s(j['currency']),
        needLocationFlag: _b(j['need_location']),
      );
}

class OrderItem {
  final int productId;
  final int? variantId;
  final String name;
  final String? nameEn;
  final String? size;
  final String? color;
  final double unitPrice;
  final int qty;
  final double lineTotal;
  const OrderItem({
    required this.productId,
    this.variantId,
    required this.name,
    this.nameEn,
    this.size,
    this.color,
    required this.unitPrice,
    required this.qty,
    required this.lineTotal,
  });
  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        productId: _i(j['product_id']),
        variantId: _iN(j['variant_id']),
        name: _s(j['name']),
        nameEn: _sN(j['name_en']),
        size: _sN(j['size']),
        color: _sN(j['color']),
        unitPrice: _d(j['unit_price']),
        qty: _i(j['qty'], 1),
        lineTotal: _d(j['line_total']),
      );
}

/// طلب متجر كما يرجعه الخادم (order/orders/track)
class StoreOrder {
  final int number;
  final String status; // new | processing | shipped | delivered | cancelled
  final String? statusLabel;
  final String channel;
  final String type;
  final double subtotal;
  final double discount;
  final String? coupon;
  final double deliveryFee;
  final double total;
  final String? address;
  final String? note;
  final String? at;
  final int itemsCount;
  final List<OrderItem> items;

  const StoreOrder({
    required this.number,
    required this.status,
    this.statusLabel,
    this.channel = 'app',
    this.type = 'delivery',
    this.subtotal = 0,
    this.discount = 0,
    this.coupon,
    this.deliveryFee = 0,
    this.total = 0,
    this.address,
    this.note,
    this.at,
    this.itemsCount = 0,
    this.items = const [],
  });

  static const List<String> flow = ['new', 'processing', 'shipped', 'delivered'];

  bool get cancelled => status == 'cancelled';

  factory StoreOrder.fromJson(Map<String, dynamic> j) => StoreOrder(
        number: _i(j['number']),
        status: _s(j['status'], 'new'),
        statusLabel: _sN(j['status_label']),
        channel: _s(j['channel'], 'app'),
        type: _s(j['type'], 'delivery'),
        subtotal: _d(j['subtotal']),
        discount: _d(j['discount']),
        coupon: _sN(j['coupon']),
        deliveryFee: _d(j['delivery_fee']),
        total: _d(j['total']),
        address: _sN(j['address']),
        note: _sN(j['note']),
        at: _sN(j['at']),
        itemsCount: _i(j['items_count']),
        items: [for (final it in _l(j['items'])) OrderItem.fromJson(it)],
      );
}

/// نتيجة store/order
class PlacedOrder {
  final int number;
  final String token;
  final String status;
  final StoreOrder? order;
  final String? whatsappUrl;
  final String? whatsappText;
  const PlacedOrder({required this.number, required this.token, required this.status, this.order, this.whatsappUrl, this.whatsappText});
  factory PlacedOrder.fromJson(Map<String, dynamic> j) {
    final w = _m(j['whatsapp']);
    return PlacedOrder(
      number: _i(j['number']),
      token: _s(j['token']),
      status: _s(j['status'], 'new'),
      order: j['order'] is Map ? StoreOrder.fromJson(_m(j['order'])) : null,
      whatsappUrl: _sN(w['url']),
      whatsappText: _sN(w['text']),
    );
  }
}

class CustomerAddress {
  final int id;
  final String label;
  final String? district;
  final String? details;
  final double? lat;
  final double? lng;
  final bool isDefault;
  const CustomerAddress({required this.id, required this.label, this.district, this.details, this.lat, this.lng, this.isDefault = false});
  String get summary => [district, details].whereType<String>().where((s) => s.trim().isNotEmpty).join('، ');
  factory CustomerAddress.fromJson(Map<String, dynamic> j) => CustomerAddress(
        id: _i(j['id']),
        label: _s(j['label']),
        district: _sN(j['district']),
        details: _sN(j['details']),
        lat: _dN(j['lat']),
        lng: _dN(j['lng']),
        isDefault: _b(j['default']),
      );
}

/// العميل المسجّل (customer/me و customer/verify)
class Customer {
  final String? name;
  final String? phone;
  final bool phoneVerified;
  final List<CustomerAddress> addresses;
  final Set<int> storeFavorites;
  const Customer({this.name, this.phone, this.phoneVerified = false, this.addresses = const [], this.storeFavorites = const {}});
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        name: _sN(j['name']),
        phone: _sN(j['phone']),
        phoneVerified: _b(j['phone_verified']) || _b(j['verified']),
        addresses: [for (final a in _l(j['addresses'])) CustomerAddress.fromJson(a)],
        storeFavorites: {for (final x in (j['store_favorites'] is List ? j['store_favorites'] as List : const [])) _i(x)},
      );
  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'phone_verified': phoneVerified,
        'addresses': [
          for (final a in addresses)
            {'id': a.id, 'label': a.label, 'district': a.district, 'details': a.details, 'lat': a.lat, 'lng': a.lng, 'default': a.isDefault}
        ],
        'store_favorites': storeFavorites.toList(),
      };
}

/// نتيجة طلب رمز التحقق
class OtpRequest {
  final int resendIn;
  final String? channel;
  final String? masked;
  final String? devCode;
  /// رمز القناة (whatsapp | sms | ...) — يُترجم في الواجهة؛ channel تسمية الخادم العربية احتياطاً
  final String? method;
  const OtpRequest({this.resendIn = 60, this.channel, this.masked, this.devCode, this.method});
  factory OtpRequest.fromJson(Map<String, dynamic> j) => OtpRequest(
        resendIn: _i(j['resend_in'], 60),
        channel: _sN(j['channel']),
        masked: _sN(j['masked']),
        devCode: _sN(j['dev_code']),
        method: _sN(j['method']),
      );
}
