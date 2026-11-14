// =====================================================================
// عميل HTTP لواجهة المنشأة: {AppConfig.apiBase}/{المسار}
// • كل الطلبات JSON. أي رد غير 2xx يرمي ApiException برسالة الخادم كما هي إن وُجدت
//   ({error} لأخطاء العمل، أول رسالة من {errors} لأخطاء التحقق، أو {message}).
// • X-ZS-Customer: 1 دائماً (يطلبها الخادم لمسارات حساب العميل)، وX-ZS-Device بعد الدخول.
// • ?lang=en حين تكون الواجهة إنجليزية ⇒ رسائل الخادم المترجمة تصل بالإنجليزية.
// • لا يحسب أي سعر: يرسل المعرفات والكميات ويعيد ما يقوله الخادم.
// =====================================================================
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// نوع الخطأ حين لا توجد رسالة من الخادم (تترجمه الواجهة)
enum ApiErrorKind { notConfigured, offline, timeout, http, badResponse }

class ApiException implements Exception {
  final ApiErrorKind kind;
  final int status; // 0 = لا اتصال
  /// رسالة الخادم كما هي (null ⇒ الواجهة تعرض رسالة عامة حسب kind/status)
  final String? message;
  final Map<String, dynamic>? body;

  const ApiException(this.kind, {this.status = 0, this.message, this.body});

  bool get offline => kind == ApiErrorKind.offline || kind == ApiErrorKind.timeout;

  @override
  String toString() => message ?? 'ApiException($kind, $status)';
}

class ApiClient {
  ApiClient({required this.baseUrl, this.configured = true, http.Client? client, this.timeout = const Duration(seconds: 20)})
      : _client = client ?? http.Client();

  final String baseUrl;

  /// مفتاح الموقع غير مكتوب في app_config.dart ⇒ لا اتصال (رسالة «غير مربوط بالخادم»)
  final bool configured;
  final Duration timeout;
  final http.Client _client;

  /// رمز الجهاز بعد تسجيل الدخول (customer/verify)
  String? deviceToken;

  /// لغة الواجهة (ar | en) — تُرسل ?lang=en للإنجليزية
  String lang = 'ar';

  Uri uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final q = <String, String>{...?query};
    if (lang == 'en') q['lang'] = 'en';
    final u = Uri.parse('$base/$path');
    return q.isEmpty ? u : u.replace(queryParameters: q);
  }

  Map<String, String> headers([Map<String, String>? extra]) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-ZS-Customer': '1',
        if (deviceToken != null && deviceToken!.isNotEmpty) 'X-ZS-Device': deviceToken!,
        ...?extra,
      };

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query, Map<String, String>? extraHeaders}) =>
      _send(() => _client.get(uri(path, query), headers: headers(extraHeaders)));

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic> body = const {}, Map<String, String>? extraHeaders]) =>
      _send(() => _client.post(uri(path), headers: headers(extraHeaders), body: jsonEncode(body)));

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    if (!configured) throw const ApiException(ApiErrorKind.notConfigured);
    http.Response r;
    try {
      r = await call().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(ApiErrorKind.timeout);
    } catch (_) {
      throw const ApiException(ApiErrorKind.offline);
    }
    dynamic data;
    try {
      data = r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      data = null;
    }
    final map = data is Map ? Map<String, dynamic>.from(data) : null;
    if (r.statusCode >= 200 && r.statusCode < 300) {
      if (map == null) throw ApiException(ApiErrorKind.badResponse, status: r.statusCode);
      return map;
    }
    throw ApiException(ApiErrorKind.http, status: r.statusCode, message: serverMessage(map, r.statusCode), body: map);
  }

  /// رسالة الخادم: {error} ثم أول رسالة من {errors} ثم {message} (عدا 500 — رسالة تقنية لا تُعرض)
  static String? serverMessage(Map<String, dynamic>? d, int code) {
    if (d == null) return null;
    final e = d['error'];
    if (e is String && e.trim().isNotEmpty) return e;
    final errors = d['errors'];
    if (errors is Map) {
      for (final v in errors.values) {
        if (v is List && v.isNotEmpty) return v.first.toString();
        if (v is String && v.isNotEmpty) return v;
      }
    }
    final m = d['message'];
    if (m is String && m.trim().isNotEmpty && code < 500) return m;
    return null;
  }
}
