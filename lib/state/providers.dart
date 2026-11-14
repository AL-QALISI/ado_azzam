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
  /// قاعدة الكمية (أقل كمية وخطوتها) كما عرفها التطبيق آخر مرة من بيانات المنتج
  final int minQty;
  final int qtyStep;
  /// القاعدة جاءت من المتغيّر نفسه (لا تُستبدل بقاعدة المنتج من بطاقات القوائم)
  final bool variantRule;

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
    this.maxQty = kDefaultMaxLineQty,
    this.minQty = 1,
    this.qtyStep = 1,
    this.variantRule = false,
  });

  QtyRule get rule => QtyRule(min: minQty, step: qtyStep);

  String get key => '$productId:${variantId ?? 0}';

  CartLine copyWith({int? qty, int? maxQty, QtyRule? rule, bool? variantRule}) => CartLine(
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
        minQty: rule?.min ?? minQty,
        qtyStep: rule?.step ?? qtyStep,
        variantRule: variantRule ?? this.variantRule,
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
        'min_qty': minQty,
        'qty_step': qtyStep,
        if (variantRule) 'rule_v': true,
      };

  static CartLine? fromJson(dynamic j) {
    if (j is! Map) return null;
    final pid = j['product_id'];
    final qty = j['qty'];
    if (pid is! num || qty is! num) return null;
    return CartLine(
      productId: pid.toInt(),
      variantId: j['variant_id'] is num ? (j['variant_id'] as num).toInt() : null,
      qty: qty.toInt() < 1 ? 1 : qty.toInt(), // قواعد البيع وسقف السطر تُطبَّق عند وصول الإعدادات (normalizeAll)
      name: '${j['name'] ?? ''}',
      nameEn: j['name_en'] as String?,
      image: j['image'] as String?,
      size: j['size'] as String?,
      color: j['color'] as String?,
      colorEn: j['color_en'] as String?,
      colorHex: j['color_hex'] as String?,
      // 99 محفوظ في السلال القديمة كان السقف الثابت السابق لا مخزوناً حقيقياً ⇒ غير معروف (يتحدّث من عرض السعر)
      maxQty: j['max_qty'] is num && (j['max_qty'] as num).toInt() != 99 ? (j['max_qty'] as num).toInt() : kDefaultMaxLineQty,
      minQty: j['min_qty'] is num && (j['min_qty'] as num) >= 1 ? (j['min_qty'] as num).toInt() : 1,
      qtyStep: j['qty_step'] is num && (j['qty_step'] as num) >= 1 ? (j['qty_step'] as num).toInt() : 1,
      variantRule: j['rule_v'] == true,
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

  /// سقف كمية السطر من store/config.max_line_qty: null ما دامت الإعدادات لم تصل بعد
  /// (تعذّر جلبها ⇒ الافتراضي 999). قواعد البيع لا تُطبَّق على الكميات المحفوظة قبل معرفة السقف،
  /// فتكون النتيجة واحدة أياً وصل أولاً: بيانات المنتج أو الإعدادات.
  int? get _lineCapOrNull {
    final c = ref.read(configProvider);
    if (c.hasValue) return c.value!.maxLineQty;
    if (c.hasError) return kDefaultMaxLineQty;
    return null;
  }

  int get _lineCap => _lineCapOrNull ?? kDefaultMaxLineQty;

  /// أقرب كمية مسموحة داخل الحدود — الدالة الوحيدة لكل المسارات (الإضافة، العداد، قواعد المنتج، سقف السطر):
  /// تُقرَّب [qty] لأعلى لأقرب كمية مسموحة بالقاعدة، فإن تجاوزت الحد فأكبر كمية مسموحة تحته.
  /// الحد = الأقل من المخزون [maxQty] (≤ 0 ⇒ غير معروف) و[lineCap].
  /// null ⇒ لا توجد كمية مسموحة أصلاً داخل الحد (مثلاً أقل كمية 12 والحد 5): يُترك السطر ويظهر خطأ السطر.
  static int? fitQty(int qty, QtyRule rule, int maxQty, int lineCap) {
    final stock = maxQty > 0 ? maxQty : kDefaultMaxLineQty;
    final cap = stock < lineCap ? stock : lineCap;
    final top = rule.maxWithin(cap);
    if (top == null) return null;
    final n = rule.normalize(qty);
    return n > top ? top : n;
  }

  /// هل لا توجد كمية مسموحة لهذا السطر داخل مخزونه وسقف السطر؟ (تظهر رسالة في السطر)
  bool noAllowedQty(CartLine l) => fitQty(l.qty, l.rule, l.maxQty, _lineCap) == null;

  /// إضافة (أو زيادة سطر موجود) بحدّ المتوفر الذي أرسله الخادم وبقاعدة الكمية.
  /// يرجع الكمية الجديدة للسطر (تساوي القديمة ⇒ بلغ أعلى كمية مسموحة).
  int add(CartLine line) {
    final i = state.indexWhere((l) => l.key == line.key);
    final int qty;
    if (i >= 0) {
      final cur = state[i];
      qty = fitQty(cur.qty + line.qty, line.rule, line.maxQty, _lineCap) ?? cur.qty;
      final next = [...state];
      next[i] = cur.copyWith(qty: qty, maxQty: line.maxQty, rule: line.rule, variantRule: line.variantRule);
      state = next;
    } else {
      qty = fitQty(line.qty, line.rule, line.maxQty, _lineCap) ?? line.rule.min;
      state = [...state, line.copyWith(qty: qty)];
    }
    _save();
    return qty;
  }

  /// كمية السطر الحالية لمفتاحه (0 إن لم يكن في السلة)
  int qtyOf(String key) => state.where((l) => l.key == key).firstOrNull?.qty ?? 0;

  void setQty(String key, int qty) {
    if (qty <= 0) return remove(key);
    state = [
      for (final l in state)
        if (l.key == key) l.copyWith(qty: fitQty(qty, l.rule, l.maxQty, _lineCap) ?? l.qty) else l
    ];
    _save();
  }

  /// يحدّث قاعدة الكمية لأسطر منتج من بياناته الأحدث، ثم يعدّل أي كمية مخالفة بـ[fitQty].
  /// [ruleOf] يرجع قاعدة المتغيّر (أو المنتج)، و[fromVariant] هل هي خاصة بالمتغيّر.
  /// [productLevelOnly]: من بطاقات القوائم (لا تعرف المتغيّرات) ⇒ لا تمس سطراً قاعدته من متغيّره.
  /// قبل وصول الإعدادات تُحفظ القاعدة فقط، والتعديل يتم في [normalizeAll] عند وصولها.
  /// يرجع الأسطر التي عُدّلت كميتها (للإشعار).
  List<CartLine> applyRules(
    int productId,
    QtyRule Function(int? variantId) ruleOf, {
    bool Function(int? variantId)? fromVariant,
    bool productLevelOnly = false,
  }) {
    final raised = <CartLine>[];
    var changed = false;
    final cap = _lineCapOrNull;
    final next = [
      for (final l in state)
        () {
          if (l.productId != productId || (productLevelOnly && l.variantRule)) return l;
          final r = ruleOf(l.variantId);
          final fv = fromVariant?.call(l.variantId) ?? false;
          // المخزون لا يدخل هنا (قد يكون قديماً، والخادم يتحقق منه)؛ القاعدة وسقف السطر فقط
          final q = cap == null ? l.qty : (fitQty(l.qty, r, 0, cap) ?? l.qty);
          if (r == l.rule && q == l.qty && fv == l.variantRule) return l;
          changed = true;
          final u = l.copyWith(qty: q, rule: r, variantRule: fv);
          if (q != l.qty) raised.add(u);
          return u;
        }()
    ];
    if (changed) {
      state = next;
      _save();
    }
    return raised;
  }

  /// من عرض سعر الخادم: إن أرسل min_qty/qty_step في السطر (اختياري) تُحدَّث القاعدة وتُرفع الكمية
  List<CartLine> applyQuoteRules(List<QuoteLine> lines) {
    final raised = <CartLine>[];
    for (final q in lines) {
      final r = q.qtyRule;
      if (r == null) continue;
      final vid = q.variantId;
      raised.addAll(applyRules(
        q.productId,
        (v) => (v ?? 0) == (vid ?? 0) ? r : _ruleOfLine(q.productId, v),
        fromVariant: (v) => (v ?? 0) == (vid ?? 0) ? vid != null : _lineVariantRule(q.productId, v),
      ));
    }
    return raised;
  }

  QtyRule _ruleOfLine(int productId, int? variantId) =>
      state.where((l) => l.productId == productId && (l.variantId ?? 0) == (variantId ?? 0)).firstOrNull?.rule ?? QtyRule.none;
  bool _lineVariantRule(int productId, int? variantId) =>
      state.where((l) => l.productId == productId && (l.variantId ?? 0) == (variantId ?? 0)).firstOrNull?.variantRule ?? false;

  /// عند وصول الإعدادات: كل سطر بـ[fitQty] بقاعدته المحفوظة وسقف السطر [cap] (store/config.max_line_qty).
  /// لا كمية مسموحة أصلاً (السقف أقل من أقل كمية) ⇒ يُترك السطر ويظهر خطأ السطر.
  /// يرجع الأسطر التي عُدّلت (للإشعار).
  List<CartLine> normalizeAll(int cap) {
    final adjusted = <CartLine>[];
    final next = [
      for (final l in state)
        () {
          final q = fitQty(l.qty, l.rule, 0, cap) ?? l.qty;
          if (q == l.qty) return l;
          final u = l.copyWith(qty: q);
          adjusted.add(u);
          return u;
        }()
    ];
    if (adjusted.isNotEmpty) {
      state = next;
      _save();
    }
    return adjusted;
  }

  /// من تفاصيل المنتج (store/products/{id})
  List<CartLine> applyProductRules(ProductDetail p) =>
      applyRules(p.id, p.ruleForId, fromVariant: p.variantHasRule);

  /// من بطاقات القوائم (store/home و store/products): قاعدة المنتج فقط
  List<CartLine> applyCardRules(Iterable<ProductCard> cards) {
    final raised = <CartLine>[];
    final seen = <int>{};
    for (final c in cards) {
      if (!seen.add(c.id) || !state.any((l) => l.productId == c.id)) continue;
      raised.addAll(applyRules(c.id, (_) => c.qtyRule, productLevelOnly: true));
    }
    return raised;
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
