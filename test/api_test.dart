// طبقة الـAPI بخادم وهمي: المسارات والترويسات، إرسال المعرفات والكميات فقط، رسائل الخادم كما هي، والتتبع.
import 'dart:convert';

import 'package:abu_azzam/data/api_client.dart';
import 'package:abu_azzam/data/store_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

void main() {
  test('المسار على api/v1/s/{siteKey}/store مع ترويسات العميل وبلا tenant_id', () async {
    final fake = FakeStore();
    final api = StoreApi(fake.api()..deviceToken = 'dev-123');
    await api.home();
    final r = fake.requests.single;
    expect(r.url.toString(), '$testBase/store/home?lang=ar');
    expect(r.headers['Accept'], 'application/json');
    expect(r.headers['X-ZS-Customer'], '1');
    expect(r.headers['X-ZS-Device'], 'dev-123');
    expect(r.url.queryParameters.containsKey('tenant_id'), isFalse);
  });

  test('?lang= يُرسل دائماً (ar أو en) لتصل رسائل الخادم بلغة الواجهة', () async {
    final fake = FakeStore();
    await StoreApi(fake.api(lang: 'en')).config();
    await StoreApi(fake.api(lang: 'ar')).config();
    expect(fake.requests.map((r) => r.url.queryParameters['lang']), ['en', 'ar']);
  });

  test('رسائل الحارس لا تُعرض خاماً: 403 النشاط، 404 مفتاح الموقع {error, code}، 429', () async {
    for (final (path, res) in [
      ('store/home', jsonResponse({'message': 'هذا القسم غير مفعّل في نسختك. تواصل مع مزوّد النظام لتفعيله.'}, 403)),
      ('store/brands', jsonResponse({'error': 'مفتاح الموقع غير صحيح', 'code': 404}, 404)),
      ('store/categories', jsonResponse({'message': 'Too Many Attempts.'}, 429)),
    ]) {
      final fake = FakeStore()..overrides[path] = res;
      final api = StoreApi(fake.api());
      final call = path == 'store/home' ? api.home : (path == 'store/brands' ? api.brands : api.categories);
      await expectLater(call, throwsA(isA<ApiException>().having((e) => e.message, 'message', isNull)));
    }
  });

  test('رسالة عمل 403 ({ok:false, error}) وكوبون 422 تبقى من الخادم', () async {
    final fake = FakeStore()..overrides['store/reviews'] = jsonResponse({'ok': false, 'error': 'يمكنك تقييم المنتج بعد استلام طلب يحتويه'}, 403);
    expect(
      () => StoreApi(fake.api()).submitReview(7, 4, ''),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'يمكنك تقييم المنتج بعد استلام طلب يحتويه')),
    );
  });

  test('401 لطلب برمز جهاز ⇒ onUnauthorized؛ وبلا رمز لا يُستدعى', () async {
    var calls = 0;
    final fake = FakeStore()..overrides['store/orders'] = jsonResponse({'message': 'سجّل الدخول أولاً'}, 401);
    final withToken = fake.api()
      ..deviceToken = 'dev-1'
      ..onUnauthorized = () => calls++;
    await expectLater(StoreApi(withToken).myOrders(), throwsA(isA<ApiException>()));
    final guest = fake.api()..onUnauthorized = () => calls++;
    await expectLater(StoreApi(guest).myOrders(), throwsA(isA<ApiException>()));
    expect(calls, 1);
  });

  test('products: معاملات البحث والفرز والفلترة', () async {
    final fake = FakeStore()..overrides['store/products'] = {'ok': true, 'products': [shoeCard], 'meta': {'page': 1, 'per_page': 20, 'total': 37, 'last_page': 2}};
    final page = await StoreApi(fake.api()).products(const ProductQuery(q: 'حذاء', category: 1, minPrice: 100, maxPrice: 300, inStock: true, sort: 'price_asc'));
    final q = fake.requests.single.url.queryParameters;
    expect(q['q'], 'حذاء');
    expect(q['category'], '1');
    expect(q['min_price'], '100');
    expect(q['max_price'], '300');
    expect(q['in_stock'], '1');
    expect(q['sort'], 'price_asc');
    expect(page.meta.total, 37);
    expect(page.meta.hasMore, isTrue);
  });

  test('cart/quote: يرسل المعرفات والكميات والكوبون فقط — لا أسعار', () async {
    final fake = FakeStore();
    final q = await StoreApi(fake.api()).quote(const [CartItemRef(7, 11, 2), CartItemRef(7, 14, 1)], coupon: ' WELCOME10 ');
    final body = jsonDecode(fake.requests.single.body) as Map<String, dynamic>;
    expect(body['items'], [
      {'product_id': 7, 'variant_id': 11, 'qty': 2},
      {'product_id': 7, 'variant_id': 14, 'qty': 1},
    ]);
    expect(body['coupon'], 'WELCOME10');
    expect(body['type'], 'delivery');
    expect(jsonEncode(body).contains('price'), isFalse);
    expect(jsonEncode(body).contains('total'), isFalse);
    expect(q.total, 573);
  });

  test('cart/quote بمشكلة قابلة للعرض (200 + ok:false) لا يرمي استثناء', () async {
    final fake = FakeStore()..overrides['store/cart/quote'] = {'ok': false, 'errors': ['السلة فارغة'], 'lines': [], 'subtotal': 0, 'total': 0};
    final q = await StoreApi(fake.api()).quote(const [CartItemRef(7, 11, 1)]);
    expect(q.ok, isFalse);
    expect(q.errors, ['السلة فارغة']);
  });

  test('order: 422 خطأ عمل ⇒ رسالة الخادم كما هي ومعها quote', () async {
    final fake = FakeStore()
      ..overrides['store/order'] = jsonResponse({'ok': false, 'error': 'المتوفر من «حذاء رياضي» 1 فقط', 'quote': quote573Json}, 422);
    try {
      await StoreApi(fake.api()).placeOrder(channel: 'app', items: const [CartItemRef(7, 14, 3)], name: 'سالم', phone: '0551112222');
      fail('كان يجب أن يرمي');
    } on ApiException catch (e) {
      expect(e.status, 422);
      expect(e.message, 'المتوفر من «حذاء رياضي» 1 فقط');
      expect(e.body?['quote'], isNotNull);
    }
    final body = jsonDecode(fake.requests.single.body) as Map<String, dynamic>;
    expect(body['channel'], 'app');
    expect(body.containsKey('address_id'), isFalse);
  });

  test('أخطاء التحقق في Laravel ({message, errors}) ⇒ أول رسالة حقل', () async {
    final fake = FakeStore()
      ..overrides['customer/otp'] = jsonResponse({'message': 'The given data was invalid.', 'errors': {'phone': ['اكتب رقم جوال سعودي صحيح يبدأ بـ 05.']}}, 422);
    expect(
      () => StoreApi(fake.api()).requestOtp('777148413'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'اكتب رقم جوال سعودي صحيح يبدأ بـ 05.')),
    );
  });

  test('503 (منشأة مسجّلة ضريبياً / القناة متوقفة) ⇒ رسالة الخادم', () async {
    final fake = FakeStore()..overrides['store/order'] = jsonResponse({'ok': false, 'error': 'المتجر غير متاح للطلب حتى ربط الفوترة الإلكترونية'}, 503);
    expect(
      () => StoreApi(fake.api()).placeOrder(channel: 'app', items: const [CartItemRef(7, 11, 1)]),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 503).having((e) => e.message, 'message', contains('الفوترة'))),
    );
  });

  test('500 أو رد بلا JSON ⇒ لا تُعرض رسالة تقنية (message = null)', () async {
    final fake = FakeStore()..overrides['store/home'] = http.Response('<html>Server Error</html>', 500);
    expect(() => StoreApi(fake.api()).home(), throwsA(isA<ApiException>().having((e) => e.message, 'message', isNull).having((e) => e.status, 'status', 500)));
  });

  test('بلا اتصال ⇒ ApiErrorKind.offline', () async {
    final api = ApiClient(baseUrl: testBase, client: MockClient((_) async => throw http.ClientException('no network')));
    expect(() => StoreApi(api).config(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.offline)));
  });

  test('مفتاح الموقع غير مكتوب ⇒ notConfigured بلا أي طلب', () async {
    var called = false;
    final api = ApiClient(baseUrl: testBase, configured: false, client: MockClient((_) async {
      called = true;
      return http.Response('{}', 200);
    }));
    expect(() => StoreApi(api).config(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.notConfigured)));
    expect(called, isFalse);
  });

  test('track: POST والرمز في الترويسة X-ZS-Order-Token (لا في الرابط)', () async {
    final fake = FakeStore()..overrides['store/track'] = {'ok': true, 'order': orderJson['order']!};
    final o = await StoreApi(fake.api()).track(1001, 'tok-128bit');
    final r = fake.requests.single;
    expect(r.method, 'POST');
    expect(r.headers['X-ZS-Order-Token'], 'tok-128bit');
    expect(r.url.query.contains('tok-128bit'), isFalse);
    expect(jsonDecode(r.body), {'number': 1001});
    expect(o.total, 455);
  });

  test('track: خادم يرفض POST (405) ⇒ GET ?number= والرمز في الترويسة (لا في الرابط أبداً)', () async {
    final reqs = <http.Request>[];
    final api = ApiClient(
      baseUrl: testBase,
      client: MockClient((req) async {
        reqs.add(req);
        if (req.method == 'POST') return jsonResponse({'message': 'Method Not Allowed'}, 405);
        return jsonResponse({'ok': true, 'order': orderJson['order']});
      }),
    );
    final o = await StoreApi(api).track(1001, 'abc');
    expect(reqs.map((r) => r.method), ['POST', 'GET']);
    expect(reqs.last.url.queryParameters, {'number': '1001', 'lang': 'ar'});
    expect(reqs.last.headers['X-ZS-Order-Token'], 'abc');
    expect(reqs.any((r) => r.url.toString().contains('abc')), isFalse);
    expect(o.number, 1001);
  });

  test('track: رقم أو رمز خاطئ ⇒ 404 برسالة الخادم', () async {
    final fake = FakeStore()..overrides['store/track'] = jsonResponse({'ok': false, 'error': 'الطلب غير موجود'}, 404);
    expect(() => StoreApi(fake.api()).track(1, 'x'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'الطلب غير موجود')));
  });

  test('customer/verify ⇒ رمز الجهاز والعميل؛ والمفضلة بالحقل product_id', () async {
    final fake = FakeStore()
      ..overrides['customer/verify'] = {'ok': true, 'device_token': 'dev-xyz', 'customer': {'name': 'سالم', 'phone': '0551112222', 'phone_verified': true, 'store_favorites': []}}
      ..overrides['customer/favorite'] = {'ok': true, 'favorited': true, 'customer': {'store_favorites': [7]}};
    final api = StoreApi(fake.api());
    final (token, c) = await api.verifyOtp('0551112222', '123456');
    expect(token, 'dev-xyz');
    expect(c.phoneVerified, isTrue);
    final after = await api.toggleFavorite(7);
    expect(jsonDecode(fake.requests.last.body), {'product_id': 7});
    expect(after?.storeFavorites, {7});
  });
}
