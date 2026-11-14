// =====================================================================
// «أبو عزام للتجارة» — تطبيق متجر على منصة زاجل سوفت (الخطوة 283: store/*).
// الإعداد كله في lib/core/app_config.dart (الخادم، مفتاح الموقع، الاسم، اللون، واتساب).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/prefs.dart';
import 'data/vault.dart';
import 'i18n/strings.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await Prefs.open();
  // البيانات الحساسة في الخزنة الآمنة (مع ترحيلها من shared_preferences لنسخ سابقة ثم حذفها هناك)
  final vault = await Vault.open(SecureStorageBackend(), prefs);
  final strings = await StringsBundle.load();
  runApp(
    ProviderScope(
      // لا إعادة محاولة تلقائية: الخطأ يظهر للمستخدم مع زر «إعادة المحاولة»
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        vaultProvider.overrideWithValue(vault),
        stringsBundleProvider.overrideWithValue(strings),
      ],
      child: const StoreApp(),
    ),
  );
}
