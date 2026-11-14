// =====================================================================
// عميل HTTP لواجهة المنشأة: {AppConfig.apiBase}/{المسار}
// • كل الطلبات JSON. أي رد غير 2xx يرمي ApiException برسالة الخادم كما هي إن وُجدت
//   ({error} لأخطاء العمل، أول رسالة من {errors} لأخطاء التحقق، أو {message}).
// • X-ZS-Customer: 1 دائماً (يطلبها الخادم لمسارات حساب العميل)، وX-ZS-Device بعد الدخول.
// • ?lang=ar أو ?lang=en دائماً ⇒ رسائل الخادم بلغة الواجهة (لا تتبع لغة المنشأة الافتراضية).
// • رسائل «الحارس» (403 النشاط/الخطة، 404 مفتاح الموقع، 429) لا تُعرض خاماً — الواجهة تعرض رسالة عامة مترجمة.
//   رسائل العمل ({ok:false, error}) والتحقق (422) تُعرض كما أرسلها الخادم.
// • 401 لطلب يحمل رمز الجهاز ⇒ onUnauthorized (الجلسة انتهت على الخادم).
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

  /// لغة الواجهة (ar | en) — تُرسل ?lang= مع كل طلب
  String lang = 'ar';

  /// يُستدعى عند 401 لطلب أُرسل برمز جهاز (تمسح الجلسة به)
  void Function()? onUnauthorized;

  Uri uri(String path, [Map<String, String>? query]) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final q = <String, String>{...?query};
    q['lang'] = lang == 'en' ? 'en' : 'ar';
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

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query, Map<String, String>? extraHeaders}) {
    final h = headers(extraHeaders);
    return _send(() => _client.get(uri(path, query), headers: h), h.containsKey('X-ZS-Device'));
  }

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic> body = const {}, Map<String, String>? extraHeaders]) {
    final h = headers(extraHeaders);
    return _send(() => _client.post(uri(path), headers: h, body: jsonEncode(body)), h.containsKey('X-ZS-Device'));
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call, bool authed) async {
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
    if (r.statusCode == 401 && authed) onUnauthorized?.call();
    throw ApiException(ApiErrorKind.http, status: r.statusCode, message: serverMessage(map, r.statusCode), body: map);
  }

  /// ردّ من «الحارس» لا من منطق المتجر: 429، أو 403 بلا {ok:false}، أو {error, code} من SiteApiAccess (مفتاح/خطة)
  static bool isGuard(Map<String, dynamic>? d, int code) {
    if (code == 429) return true;
    if (d != null && d.containsKey('code') && d['ok'] != false) return true;
    if (code == 403 && (d == null || d['ok'] != false)) return true;
    return false;
  }

  /// رسالة الخادم: {error} ثم أول رسالة من {errors} ثم {message}. null ⇒ رسالة عامة مترجمة في الواجهة
  /// (رد الحارس، 401، 500، أو بلا JSON).
  static String? serverMessage(Map<String, dynamic>? d, int code) {
    if (d == null || code == 401 || isGuard(d, code)) return null;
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
