// =====================================================================
// حالة التطبيق (Riverpod): الاتصال، اللغة، بيانات المتجر، السلة، الجلسة، الطلبات المحفوظة.
// =====================================================================
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_config.dart';
import '../data/api_client.dart';
import '../data/models.dart';
import '../data/prefs.dart';
import '../data/store_api.dart';
import '../data/vault.dart';
import '../i18n/strings.dart';

// ---------------------------------------------------------------------
// أساسيات تُحقن من main.dart (وتُستبدل في الاختبارات)
// ---------------------------------------------------------------------
final prefsProvider = Provider<Prefs>((ref) => throw UnimplementedError('prefsProvider يُحقن من main.dart'));
final stringsBundleProvider = Provider<StringsBundle>((ref) => throw UnimplementedError('stringsBundleProvider يُحقن من main.dart'));

final vaultProvider = Provider<Vault>((ref) => throw UnimplementedError('vaultProvider يُحقن من main.dart'));

/// العميل يُنشأ ومعه رمز الجهاز واللغة المحفوظان ⇒ أول طلب يحمل X-ZS-Device و?lang الصحيحين
final apiClientProvider = Provider<ApiClient>((ref) {
  final saved = ref.read(prefsProvider).getString('lang');
  return ApiClient(baseUrl: AppConfig.apiBase, configured: AppConfig.isConfigured, timeout: AppConfig.apiTimeout)
    ..deviceToken = ref.read(vaultProvider).get(Vault.kToken)
    ..lang = kSupportedLangs.contains(saved) ? saved! : 'ar';
});
final storeApiProvider = Provider<StoreApi>((ref) => StoreApi(ref.watch(apiClientProvider)));

/// قيمة بسيطة قابلة للتغيير (بديل StateProvider في Riverpod 3)
class Setter<T> extends Notifier<T> {
  Setter(this._initial);
  final T _initial;
  @override
  T build() => _initial;
  void set(T v) => state = v;
}

// ---------------------------------------------------------------------
// اللغة
// ---------------------------------------------------------------------
class LangNotifier extends Notifier<String> {
  @override
  String build() {
    final saved = ref.read(prefsProvider).getString('lang');
    final code = kSupportedLangs.contains(saved) ? saved! : 'ar'; // الافتراضي العربية
    ref.read(apiClientProvider).lang = code;
    return code;
  }

  Future<void> set(String code) async {
    if (!kSupportedLangs.contains(code) || code == state) return;
    ref.read(apiClientProvider).lang = code;
    state = code;
    await ref.read(prefsProvider).setString('lang', code);
  }

  Future<void> toggle() => set(state == 'ar' ? 'en' : 'ar');
}

final langProvider = NotifierProvider<LangNotifier, String>(LangNotifier.new);
final trProvider = Provider<Tr>((ref) => Tr(ref.watch(langProvider), ref.watch(stringsBundleProvider)));

// ---------------------------------------------------------------------
// بيانات المتجر من الخادم
// ---------------------------------------------------------------------
final configProvider = FutureProvider<StoreConfig>((ref) => ref.watch(storeApiProvider).config());
final homeProvider = FutureProvider<HomeData>((ref) => ref.watch(storeApiProvider).home());
final categoriesProvider = FutureProvider<List<StoreCategory>>((ref) => ref.watch(storeApiProvider).categories());
final brandsProvider = FutureProvider<List<BrandRef>>((ref) => ref.watch(storeApiProvider).brands());
final productProvider = FutureProvider.autoDispose.family<ProductDetail, int>((ref, id) => ref.watch(storeApiProvider).product(id));

/// العملة للعرض كما كتبها صاحب المتجر في الإعدادات (لا تحويل تلقائي — «ريال» قد يكون يمنياً)
final currencyProvider = Provider<String>((ref) => ref.watch(configProvider).value?.currency ?? '');

/// رقم واتساب المتجر من إعدادات المتجر في الخادم (فارغ ⇒ لا يظهر زر واتساب)
final whatsappProvider = Provider<String>((ref) => ref.watch(configProvider).value?.whatsapp ?? '');

/// ألوان شارات بطاقة المنتج وشكلها من store/config.badges (قبل وصول الرد أو عند الخطأ ⇒ الافتراضي)
final badgesProvider = Provider<StoreBadges>((ref) => ref.watch(configProvider).value?.badges ?? StoreBadges.defaults);

// ---------------------------------------------------------------------
// السلة: معرفات وكميات + لقطة عرض (الاسم والصورة والمقاس واللون) — بلا أسعار
// ---------------------------------------------------------------------
class CartLine {
  final int productId;
  final int? variantId;
  final int qty;
  final String name;
  final String? nameEn;
  final String? image;
  final String? size;
  final String? color;
  final String? colorEn;
  final String? colorHex;
  final int maxQty;

  const CartLine({
    required this.productId,
    this.variantId,
    required this.qty,
    required this.name,
    this.nameEn,
    this.image,
    this.size,
    this.color,
    this.colorEn,
    this.colorHex,
    this.maxQty = 99,
  });

  String get key => '$productId:${variantId ?? 0}';

  CartLine copyWith({int? qty, int? maxQty}) => CartLine(
        productId: productId,
        variantId: variantId,
        qty: qty ?? this.qty,
        name: name,
        nameEn: nameEn,
        image: image,
        size: size,
        color: color,
        colorEn: colorEn,
        colorHex: colorHex,
        maxQty: maxQty ?? this.maxQty,
      );

  CartItemRef get ref => CartItemRef(productId, variantId, qty);

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'variant_id': variantId,
        'qty': qty,
        'name': name,
        'name_en': nameEn,
        'image': image,
        'size': size,
        'color': color,
        'color_en': colorEn,
        'color_hex': colorHex,
        'max_qty': maxQty,
      };

  static CartLine? fromJson(dynamic j) {
    if (j is! Map) return null;
    final pid = j['product_id'];
    final qty = j['qty'];
    if (pid is! num || qty is! num) return null;
    return CartLine(
      productId: pid.toInt(),
      variantId: j['variant_id'] is num ? (j['variant_id'] as num).toInt() : null,
      qty: qty.toInt().clamp(1, 99),
      name: '${j['name'] ?? ''}',
      nameEn: j['name_en'] as String?,
      image: j['image'] as String?,
      size: j['size'] as String?,
      color: j['color'] as String?,
      colorEn: j['color_en'] as String?,
      colorHex: j['color_hex'] as String?,
      maxQty: j['max_qty'] is num ? (j['max_qty'] as num).toInt() : 99,
    );
  }
}

class CartNotifier extends Notifier<List<CartLine>> {
  static const _key = 'cart.v1';

  @override
  List<CartLine> build() {
    final raw = ref.read(prefsProvider).getJson(_key);
    if (raw is! List) return const [];
    return [for (final x in raw) ?CartLine.fromJson(x)];
  }

  void _save() => unawaited(ref.read(prefsProvider).setJson(_key, [for (final l in state) l.toJson()]));

  int get count => state.fold(0, (s, l) => s + l.qty);

  /// إضافة (أو زيادة سطر موجود) بحدّ المتوفر الذي أرسله الخادم
  void add(CartLine line) {
    final i = state.indexWhere((l) => l.key == line.key);
    final cap = line.maxQty > 0 ? line.maxQty : 99;
    if (i >= 0) {
      final cur = state[i];
      final next = [...state];
      next[i] = cur.copyWith(qty: (cur.qty + line.qty).clamp(1, cap), maxQty: line.maxQty);
      state = next;
    } else {
      state = [...state, line.copyWith(qty: line.qty.clamp(1, cap))];
    }
    _save();
  }

  void setQty(String key, int qty) {
    if (qty <= 0) return remove(key);
    state = [
      for (final l in state)
        if (l.key == key) l.copyWith(qty: qty.clamp(1, l.maxQty > 0 ? l.maxQty : 99)) else l
    ];
    _save();
  }

  /// يحدّث سقف الكمية من عرض سعر الخادم (max_qty لكل سطر)
  void syncMax(List<QuoteLine> lines) {
    var changed = false;
    final next = [
      for (final l in state)
        () {
          final q = lines.where((x) => x.productId == l.productId && (x.variantId ?? 0) == (l.variantId ?? 0)).firstOrNull;
          if (q != null && q.maxQty > 0 && q.maxQty != l.maxQty) {
            changed = true;
            return l.copyWith(maxQty: q.maxQty);
          }
          return l;
        }()
    ];
    if (changed) {
      state = next;
      _save();
    }
  }

  void remove(String key) {
    state = [for (final l in state) if (l.key != key) l];
    _save();
  }

  void clear() {
    state = const [];
    _save();
  }
}

final cartProvider = NotifierProvider<CartNotifier, List<CartLine>>(CartNotifier.new);
final cartCountProvider = Provider<int>((ref) => ref.watch(cartProvider).fold(0, (s, l) => s + l.qty));

final couponProvider = NotifierProvider<Setter<String?>, String?>(() => Setter<String?>(null));
final orderTypeProvider = NotifierProvider<Setter<String>, String>(() => Setter<String>('delivery'));

/// موقع العميل (حين يطلبه وضع التوصيل «النطاقات القائمة»)
final locationProvider = NotifierProvider<Setter<(double, double)?>, (double, double)?>(() => Setter<(double, double)?>(null));

/// عرض السعر من الخادم لكل تغيير في السلة/الكوبون/النوع/الموقع (بتأخير قصير يجمع النقرات المتتالية)
final quoteProvider = FutureProvider.autoDispose<Quote?>((ref) async {
  final lines = ref.watch(cartProvider);
  final coupon = ref.watch(couponProvider);
  final type = ref.watch(orderTypeProvider);
  final loc = ref.watch(locationProvider);
  ref.watch(langProvider); // رسائل الخادم بلغة الواجهة
  ref.watch(sessionProvider.select((s) => s.token)); // الدخول/الخروج يغيّر الكوبون «لكل عميل»
  if (lines.isEmpty) return null;
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (cancelled) return null;
  final q = await ref.read(storeApiProvider).quote(
        [for (final l in lines) l.ref],
        coupon: coupon,
        type: type,
        lat: loc?.$1,
        lng: loc?.$2,
      );
  return q;
});

// ---------------------------------------------------------------------
// الجلسة (حساب العميل: OTP ← رمز الجهاز)
// ---------------------------------------------------------------------
class SessionState {
  final String? token;
  final Customer? customer;
  const SessionState({this.token, this.customer});
  bool get loggedIn => token != null && token!.isNotEmpty;
  Set<int> get favorites => customer?.storeFavorites ?? const {};
}

class SessionNotifier extends Notifier<SessionState> {
  StoreApi get _api => ref.read(storeApiProvider);

  /// صار true حين أنهى الخادم الجلسة (401) — شاشة الإتمام تعرض «انتهت الجلسة…»
  bool expired = false;

  @override
  SessionState build() {
    final v = ref.read(vaultProvider);
    final token = v.get(Vault.kToken);
    Customer? customer;
    final raw = v.get(Vault.kCustomer);
    if (raw != null) {
      try {
        final j = jsonDecode(raw);
        if (j is Map) customer = Customer.fromJson(Map<String, dynamic>.from(j));
      } catch (_) {}
    }
    final api = ref.read(apiClientProvider);
    api.deviceToken = token;
    // أي 401 لطلب يحمل رمز الجهاز ⇒ الجلسة انتهت على الخادم: نمسحها ليظهر حقل الجوال من جديد
    api.onUnauthorized = () {
      if (state.loggedIn) {
        expired = true;
        unawaited(_clear());
      }
    };
    return SessionState(token: token, customer: customer);
  }

  Future<void> _persist() async {
    final v = ref.read(vaultProvider);
    await v.set(Vault.kToken, state.token);
    await v.set(Vault.kCustomer, state.customer == null ? null : jsonEncode(state.customer!.toJson()));
  }

  void _setCustomer(Customer? c) {
    if (c == null) return;
    state = SessionState(token: state.token, customer: c);
    unawaited(_persist());
  }

  Future<OtpRequest> requestOtp(String phone) => _api.requestOtp(phone);

  Future<void> verify(String phone, String code) async {
    final (token, customer) = await _api.verifyOtp(phone, code);
    ref.read(apiClientProvider).deviceToken = token;
    expired = false;
    state = SessionState(token: token, customer: customer);
    await _persist();
  }

  /// عند فتح «الحساب»: يحدّث البيانات ويخرج إن انتهى الدخول. بلا إنترنت: يبقى المحفوظ.
  Future<void> refresh() async {
    if (!state.loggedIn) return;
    try {
      final c = await _api.me();
      if (c == null) {
        await _clear();
      } else {
        _setCustomer(c);
      }
    } on ApiException catch (e) {
      if (e.status == 401) await _clear();
    }
  }

  Future<void> logout() async {
    if (state.loggedIn) {
      try {
        await _api.logout();
      } on ApiException {
        // حتى بلا إنترنت نخرج من الجوال
      }
    }
    await _clear();
  }

  Future<void> _clear() async {
    ref.read(apiClientProvider).deviceToken = null;
    state = const SessionState();
    await _persist();
  }

  /// تبديل المفضلة على الخادم (تحديث فوري ثم تأكيد؛ الفشل يعيد الحالة ويرمي الخطأ)
  Future<void> toggleFavorite(int productId) async {
    final c = state.customer ?? const Customer();
    final before = c.storeFavorites;
    final optimistic = {...before};
    if (!optimistic.remove(productId)) optimistic.add(productId);
    state = SessionState(token: state.token, customer: _withFavs(c, optimistic));
    try {
      final updated = await _api.toggleFavorite(productId);
      if (updated != null) _setCustomer(updated);
      ref.invalidate(favoritesListProvider);
    } on ApiException {
      state = SessionState(token: state.token, customer: _withFavs(c, before));
      rethrow;
    }
  }

  Customer _withFavs(Customer c, Set<int> favs) =>
      Customer(name: c.name, phone: c.phone, phoneVerified: c.phoneVerified, addresses: c.addresses, storeFavorites: favs);

  Future<void> saveAddress({required String label, String? district, String? details, required double lat, required double lng}) async {
    _setCustomer(await _api.saveAddress(label: label, district: district, details: details, lat: lat, lng: lng));
  }

  Future<void> deleteAddress(int id) async => _setCustomer(await _api.deleteAddress(id));
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

final favoritesListProvider = FutureProvider.autoDispose<List<ProductCard>>((ref) async {
  final loggedIn = ref.watch(sessionProvider.select((s) => s.loggedIn));
  if (!loggedIn) return const [];
  return ref.read(storeApiProvider).favorites();
});

final myOrdersProvider = FutureProvider.autoDispose<List<StoreOrder>>((ref) async {
  final loggedIn = ref.watch(sessionProvider.select((s) => s.loggedIn));
  if (!loggedIn) return const [];
  return ref.read(storeApiProvider).myOrders();
});

// ---------------------------------------------------------------------
// الطلبات المحفوظة على هذا الجهاز (رقم + رمز التتبع) — للضيف وللمسجّل
// ---------------------------------------------------------------------
class SavedOrder {
  final int number;
  final String token;
  final String at;
  const SavedOrder(this.number, this.token, this.at);
  Map<String, dynamic> toJson() => {'number': number, 'token': token, 'at': at};
}

class SavedOrdersNotifier extends Notifier<List<SavedOrder>> {
  @override
  List<SavedOrder> build() {
    dynamic raw;
    try {
      raw = jsonDecode(ref.read(vaultProvider).get(Vault.kOrders) ?? '[]');
    } catch (_) {
      raw = null;
    }
    if (raw is! List) return const [];
    return [
      for (final x in raw)
        if (x is Map && x['number'] is num && x['token'] is String) SavedOrder((x['number'] as num).toInt(), x['token'] as String, '${x['at'] ?? ''}')
    ];
  }

  void add(int number, String token) {
    if (token.isEmpty) return;
    final now = DateTime.now();
    final at = '${now.year}-${_two(now.month)}-${_two(now.day)} ${_two(now.hour)}:${_two(now.minute)}';
    state = [SavedOrder(number, token, at), ...state.where((o) => o.number != number)].take(30).toList();
    unawaited(ref.read(vaultProvider).set(Vault.kOrders, jsonEncode([for (final o in state) o.toJson()])));
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}

final savedOrdersProvider = NotifierProvider<SavedOrdersNotifier, List<SavedOrder>>(SavedOrdersNotifier.new);
