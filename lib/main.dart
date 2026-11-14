// =====================================================================
// «أبو عزام للتجارة» — تطبيق متجر على منصة زاجل سوفت (الخطوة 283: store/*).
// الإعداد كله في lib/core/app_config.dart (الخادم، مفتاح الموقع، الاسم، اللون، واتساب).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/prefs.dart';
import 'i18n/strings.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await Prefs.open();
  final strings = await StringsBundle.load();
  runApp(
    ProviderScope(
      // لا إعادة محاولة تلقائية: الخطأ يظهر للمستخدم مع زر «إعادة المحاولة»
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        stringsBundleProvider.overrideWithValue(strings),
      ],
      child: const StoreApp(),
    ),
  );
}
