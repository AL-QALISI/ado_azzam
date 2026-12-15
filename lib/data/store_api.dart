// =====================================================================
// واجهة المتجر وحساب العميل — كل دالة = مسار واحد من عقد الخطوة 283.
//   store/config | home | categories | brands | products | products/{id} | products/{id}/reviews
//   reviews | cart/quote | order | orders | track
//   customer/otp | verify | me | logout | favorite | favorites | address | address/delete
// القاعدة: الأسعار والخصم والتوصيل والإجمالي يحسبها الخادم؛ هنا نرسل المعرفات والكميات فقط.
// =====================================================================
import 'api_client.dart';
import 'models.dart';

/// سطر سلة يُرسل للخادم: معرفات وكمية فقط (لا سعر)
class CartItemRef {
  final int productId;
  final int? variantId;
  final int qty;
  const CartItemRef(this.productId, this.variantId, this.qty);
  Map<String, dynamic> toJson() => {'product_id': productId, if (variantId != null) 'variant_id': variantId, 'qty': qty};
}

/// خيارات فرز قائمة المنتجات (قيم الخادم)
const List<String> kSorts = ['newest', 'price_asc', 'price_desc', 'best', 'rating'];

class ProductQuery {
  final String? q;
  final int? category;
  final int? brand;
  final double? minPrice;
  final double? maxPrice;
  final bool onlyNew;
  final bool inStock;
  final String sort;
  const ProductQuery({
    this.q,
    this.category,
    this.brand,
    this.minPrice,
    this.maxPrice,
    this.onlyNew = false,
    this.inStock = false,
    this.sort = 'newest',
  });

  ProductQuery copyWith({
    String? q,
    int? category,
    int? brand,
    double? minPrice,
    double? maxPrice,
    bool? onlyNew,
    bool? inStock,
    String? sort,
    bool clearPrice = false,
    bool clearCategory = false,
    bool clearBrand = false,
  }) =>
      ProductQuery(
        q: q ?? this.q,
        category: clearCategory ? null : (category ?? this.category),
        brand: clearBrand ? null : (brand ?? this.brand),
        minPrice: clearPrice ? null : (minPrice ?? this.minPrice),
        maxPrice: clearPrice ? null : (maxPrice ?? this.maxPrice),
        onlyNew: onlyNew ?? this.onlyNew,
        inStock: inStock ?? this.inStock,
        sort: sort ?? this.sort,
      );

  int get activeFilters =>
      (minPrice != null || maxPrice != null ? 1 : 0) + (onlyNew ? 1 : 0) + (inStock ? 1 : 0) + (brand != null ? 1 : 0);

  Map<String, String> toQuery({int page = 1, int perPage = 20}) => {
        if (q != null && q!.trim().isNotEmpty) 'q': q!.trim(),
        if (category != null) 'category': '$category',
        if (brand != null) 'brand': '$brand',
        if (minPrice != null) 'min_price': _num(minPrice!),
        if (maxPrice != null) 'max_price': _num(maxPrice!),
        if (onlyNew) 'new': '1',
        if (inStock) 'in_stock': '1',
        'sort': kSorts.contains(sort) ? sort : 'newest',
        'page': '$page',
        'per_page': '$perPage',
      };

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  bool operator ==(Object other) =>
      other is ProductQuery &&
      other.q == q &&
      other.category == category &&
      other.brand == brand &&
      other.minPrice == minPrice &&
      other.maxPrice == maxPrice &&
      other.onlyNew == onlyNew &&
      other.inStock == inStock &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(q, category, brand, minPrice, maxPrice, onlyNew, inStock, sort);
}

class StoreApi {
  StoreApi(this.client);
  final ApiClient client;

  // ---------- الكتالوج ----------
  Future<StoreConfig> config() async {
    final r = await client.get('store/config');
    return StoreConfig.fromJson(r['config'] is Map ? Map<String, dynamic>.from(r['config']) : const {});
  }

  Future<Map<int, ProductCard>> stock(List<int> ids) async {
    final r = await client.get('store/stock', query: {'ids': ids.join(',')});
    final rows = r['products'] as List;
    return {
      for (final row in rows.whereType<Map<String, dynamic>>())
        if (row['id'] is int) (row['id'] as int): ProductCard.fromJson(row),
    };
  }

  Future<HomeData> home() async => HomeData.fromJson(await client.get('store/home'));

  Future<List<StoreCategory>> categories() async {
    final r = await client.get('store/categories');
    final list = r['categories'];
    return [for (final c in (list is List ? list : const [])) if (c is Map) StoreCategory.fromJson(Map<String, dynamic>.from(c))];
  }

  Future<List<BrandRef>> brands() async {
    final r = await client.get('store/brands');
    final list = r['brands'];
    return [for (final b in (list is List ? list : const [])) if (b is Map) BrandRef.fromJson(Map<String, dynamic>.from(b))];
  }

  Future<ProductsPage> products(ProductQuery q, {int page = 1, int perPage = 20}) async =>
      ProductsPage.fromJson(await client.get('store/products', query: q.toQuery(page: page, perPage: perPage)));

  Future<ProductDetail> product(int id) async {
    final r = await client.get('store/products/$id');
    return ProductDetail.fromJson(r['product'] is Map ? Map<String, dynamic>.from(r['product']) : const {});
  }

  Future<(List<Review>, PageMeta)> reviews(int productId, {int page = 1}) async {
    final r = await client.get('store/products/$productId/reviews', query: {'page': '$page'});
    final list = r['reviews'];
    return (
      [for (final x in (list is List ? list : const [])) if (x is Map) Review.fromJson(Map<String, dynamic>.from(x))],
      PageMeta.fromJson(r['meta'] is Map ? Map<String, dynamic>.from(r['meta']) : const {}),
    );
  }

  /// تقييم منتج (عميل مسجّل استلم طلباً فيه المنتج). يرجع رسالة الخادم.
  Future<String?> submitReview(int productId, int rating, String body) async {
    final r = await client.post('store/reviews', {'product_id': productId, 'rating': rating, if (body.trim().isNotEmpty) 'body': body.trim()});
    return r['message']?.toString();
  }

  // ---------- السلة والطلب ----------
  /// عرض السعر من الخادم. مشكلة قابلة للعرض ⇒ 200 مع ok:false (لا استثناء).
  Future<Quote> quote(List<CartItemRef> items, {String? coupon, String type = 'delivery', double? lat, double? lng}) async {
    final r = await client.post('store/cart/quote', {
      'items': [for (final i in items) i.toJson()],
      if (coupon != null && coupon.trim().isNotEmpty) 'coupon': coupon.trim(),
      'type': type,
      'lat': ?lat,
      'lng': ?lng,
    });
    return Quote.fromJson(r);
  }

  /// إنشاء الطلب. channel: app | whatsapp. address: {city, district, details, lat, lng} أو addressId.
  Future<PlacedOrder> placeOrder({
    required String channel,
    required List<CartItemRef> items,
    String? coupon,
    String type = 'delivery',
    String? name,
    String? phone,
    Map<String, dynamic>? address,
    int? addressId,
    String? note,
  }) async {
    final r = await client.post('store/order', {
      'channel': channel,
      'items': [for (final i in items) i.toJson()],
      if (coupon != null && coupon.trim().isNotEmpty) 'coupon': coupon.trim(),
      'type': type,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (addressId != null) 'address_id': addressId else 'address': ?address,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return PlacedOrder.fromJson(r);
  }

  Future<List<StoreOrder>> myOrders() async {
    final r = await client.get('store/orders');
    final list = r['orders'];
    return [for (final o in (list is List ? list : const [])) if (o is Map) StoreOrder.fromJson(Map<String, dynamic>.from(o))];
  }

  /// تتبع طلب بلا حساب. الرمز في الترويسة X-ZS-Order-Token دائماً — لا يوضع في الرابط أبداً
  /// (الروابط تُسجَّل في سجلات الخوادم والوسطاء). POST أولاً، وخادم لا يقبل POST (405) ⇒ GET بالترويسة نفسها.
  Future<StoreOrder> track(int number, String token) async {
    final h = {'X-ZS-Order-Token': token};
    Map<String, dynamic> r;
    try {
      r = await client.post('store/track', {'number': number}, h);
    } on ApiException catch (e) {
      if (e.status != 405) rethrow;
      r = await client.get('store/track', query: {'number': '$number'}, extraHeaders: h);
    }
    return StoreOrder.fromJson(r['order'] is Map ? Map<String, dynamic>.from(r['order']) : const {});
  }

  // ---------- حساب العميل (القائم في لارافيل) ----------
  Future<OtpRequest> requestOtp(String phone) async =>
      OtpRequest.fromJson(await client.post('customer/otp', {'method': 'auto', 'purpose': 'login', 'phone': phone}));

  /// يرجع (device_token, العميل)
  Future<(String, Customer)> verifyOtp(String phone, String code) async {
    final r = await client.post('customer/verify', {'method': 'auto', 'purpose': 'login', 'phone': phone, 'code': code});
    final token = '${r['device_token'] ?? ''}';
    if (token.isEmpty) throw const ApiException(ApiErrorKind.badResponse, status: 200);
    return (token, Customer.fromJson(r['customer'] is Map ? Map<String, dynamic>.from(r['customer']) : const {}));
  }

  /// null ⇒ الدخول لم يعد صالحاً
  Future<Customer?> me() async {
    final r = await client.get('customer/me');
    if (r['ok'] == false || r['customer'] is! Map) return null;
    return Customer.fromJson(Map<String, dynamic>.from(r['customer']));
  }

  Future<void> logout() async => client.post('customer/logout');

  /// تبديل منتج في المفضلة ⇒ العميل المحدّث
  Future<Customer?> toggleFavorite(int productId) async {
    final r = await client.post('customer/favorite', {'product_id': productId});
    return r['customer'] is Map ? Customer.fromJson(Map<String, dynamic>.from(r['customer'])) : null;
  }

  Future<List<ProductCard>> favorites() async {
    final r = await client.get('customer/favorites');
    final list = r['products'];
    return [for (final p in (list is List ? list : const [])) if (p is Map) ProductCard.fromJson(Map<String, dynamic>.from(p))];
  }

  Future<Customer?> saveAddress({required String label, String? district, String? details, required double lat, required double lng, bool isDefault = false}) async {
    final r = await client.post('customer/address', {
      'label': label,
      'district': ?district,
      'details': ?details,
      'lat': lat,
      'lng': lng,
      'default': isDefault,
    });
    return r['customer'] is Map ? Customer.fromJson(Map<String, dynamic>.from(r['customer'])) : null;
  }

  Future<Customer?> deleteAddress(int id) async {
    final r = await client.post('customer/address/delete', {'id': id});
    return r['customer'] is Map ? Customer.fromJson(Map<String, dynamic>.from(r['customer'])) : null;
  }
}
