// أدوات الاختبار: خادم وهمي (MockClient) + حقن الترجمة الحقيقية والتخزين المحلي في ProviderScope.
import 'dart:convert';
import 'dart:io';

import 'package:abu_azzam/app.dart';
import 'package:abu_azzam/data/api_client.dart';
import 'package:abu_azzam/data/prefs.dart';
import 'package:abu_azzam/data/vault.dart';
import 'package:abu_azzam/i18n/strings.dart';
import 'package:abu_azzam/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

const testBase = 'https://store.test/api/v1/s/zs_test';

StringsBundle loadStrings() => StringsBundle(
      ar: StringsBundle.parse(File('assets/lang/ar.json').readAsStringSync()),
      en: StringsBundle.parse(File('assets/lang/en.json').readAsStringSync()),
    );

http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

/// خادم وهمي للمتجر: يرد حسب المسار، ويسجّل الطلبات للفحص
class FakeStore {
  final List<http.Request> requests = [];
  Map<String, Object> overrides = {};

  late final MockClient client = MockClient((req) async {
    requests.add(req);
    final path = req.url.path.replaceFirst('/api/v1/s/zs_test/', '');
    var o = overrides[path];
    if (o is Object Function(http.Request)) o = o(req); // رد يتغيّر حسب الطلب
    if (o is http.Response) return o;
    if (o != null) return jsonResponse(o);
    switch (path) {
      case 'store/config':
        return jsonResponse(configJson);
      case 'store/home':
        return jsonResponse(homeJson);
      case 'store/categories':
        return jsonResponse(categoriesJson);
      case 'store/brands':
        return jsonResponse(brandsJson);
      case 'store/products/7':
        return jsonResponse(productJson);
      case 'store/cart/quote':
        return jsonResponse(quote573Json);
      case 'store/order':
        return jsonResponse(orderJson);
      default:
        return jsonResponse({'ok': false, 'error': 'غير موجود'}, 404);
    }
  });

  ApiClient api({String lang = 'ar'}) => ApiClient(baseUrl: testBase, client: client)..lang = lang;
}

/// يبني التطبيق كاملاً بخادم وهمي ولغة محددة وحجم شاشة محدد
Future<FakeStore> pumpStoreApp(
  WidgetTester tester, {
  String lang = 'ar',
  String initialLocation = '/home',
  Size size = const Size(360, 780),
  Map<String, Object> prefs = const {},
  Map<String, String> secrets = const {},
  FakeStore? store,
}) async {
  final fake = store ?? FakeStore();
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lang': lang, ...prefs});
  final p = await Prefs.open();
  final vault = await Vault.open(MemoryBackend(secrets), p);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(p),
        stringsBundleProvider.overrideWithValue(loadStrings()),
        vaultProvider.overrideWithValue(vault),
        apiClientProvider.overrideWithValue(fake.api(lang: lang)..deviceToken = vault.get(Vault.kToken)),
      ],
      child: StoreApp(initialLocation: initialLocation),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

TextDirection directionOf(WidgetTester tester, Finder f) => Directionality.of(tester.element(f));
