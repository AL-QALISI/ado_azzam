// =====================================================================
// خزنة البيانات الحساسة (flutter_secure_storage: Keystore في أندرويد وKeychain في iOS):
//   • session.token     رمز الجهاز بعد الدخول (X-ZS-Device) — من يملكه يتصرّف باسم العميل.
//   • session.customer  بيانات العميل (الاسم، الجوال، العناوين بإحداثياتها، المفضلة).
//   • orders.saved      رموز تتبع الطلبات (32 حرفاً) — من يملكها يرى الطلب وعنوانه.
// تُقرأ كلها مرة واحدة عند فتح التطبيق (Vault.open) فتبقى القراءة متزامنة، والكتابة تُرسل للخزنة.
// ترحيل: نسخ قديمة حفظتها في shared_preferences ⇒ تُنقل هنا ثم تُحذف من هناك.
// النسخ الاحتياطي مطفأ في AndroidManifest (allowBackup=false + قواعد استثناء) فلا تخرج من الجهاز.
// =====================================================================
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'prefs.dart';

/// واجهة التخزين الآمن (تُستبدل بذاكرة في الاختبارات)
abstract class SecretBackend {
  Future<Map<String, String>> readAll();
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureStorageBackend implements SecretBackend {
  SecureStorageBackend([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  @override
  Future<Map<String, String>> readAll() => _s.readAll();
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class MemoryBackend implements SecretBackend {
  MemoryBackend([Map<String, String>? initial]) : data = {...?initial};
  final Map<String, String> data;
  @override
  Future<Map<String, String>> readAll() async => {...data};
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class Vault {
  Vault._(this._backend, this._cache);
  final SecretBackend _backend;
  final Map<String, String> _cache;

  static const kToken = 'session.token';
  static const kCustomer = 'session.customer';
  static const kOrders = 'orders.saved';
  static const keys = [kToken, kCustomer, kOrders];

  /// يفتح الخزنة ويرحّل القيم القديمة من shared_preferences ثم يحذفها منها
  static Future<Vault> open(SecretBackend backend, Prefs prefs) async {
    Map<String, String> all;
    try {
      all = await backend.readAll();
    } catch (_) {
      all = {}; // خزنة تالفة (resetOnError) ⇒ نبدأ فارغين: يسجّل العميل الدخول من جديد
    }
    final cache = {for (final k in keys) if (all[k] != null) k: all[k]!};
    for (final k in keys) {
      final old = prefs.getString(k);
      if (old == null) continue;
      if (!cache.containsKey(k)) {
        cache[k] = old;
        try {
          await backend.write(k, old);
        } catch (_) {}
      }
      await prefs.setString(k, null);
    }
    return Vault._(backend, cache);
  }

  String? get(String key) => _cache[key];

  Future<void> set(String key, String? value) async {
    if (value == null) {
      _cache.remove(key);
      try {
        await _backend.delete(key);
      } catch (_) {}
    } else {
      _cache[key] = value;
      try {
        await _backend.write(key, value);
      } catch (_) {}
    }
  }
}
