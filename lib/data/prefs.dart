// تخزين محلي غير حساس (shared_preferences): اللغة والسلة (معرفات وكميات وأسماء للعرض) فقط.
// رمز الجهاز ورموز التتبع وبيانات العميل ليست هنا: هي في الخزنة الآمنة (lib/data/vault.dart).
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Prefs {
  Prefs(this._p);
  final SharedPreferences _p;

  static Future<Prefs> open() async => Prefs(await SharedPreferences.getInstance());

  String? getString(String k) => _p.getString(k);

  Future<void> setString(String k, String? v) async {
    if (v == null) {
      await _p.remove(k);
    } else {
      await _p.setString(k, v);
    }
  }

  dynamic getJson(String k) {
    final s = _p.getString(k);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  Future<void> setJson(String k, Object? v) => setString(k, v == null ? null : jsonEncode(v));
}
