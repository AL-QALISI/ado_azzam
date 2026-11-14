// جذر التطبيق: سمة الهوية (core/theme.dart) + اللغة والاتجاه (RTL للعربية، LTR للإنجليزية) + المسارات.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_config.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'data/models.dart';
import 'state/providers.dart';
import 'ui/widgets/common.dart' show qtyTrimmedText;

/// لإظهار إشعار من جذر التطبيق أياً كانت الشاشة المفتوحة (مثل قصّ كمية السلة عند وصول الإعدادات)
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

class StoreApp extends ConsumerStatefulWidget {
  const StoreApp({super.key, this.initialLocation = '/home'});
  final String initialLocation;

  @override
  ConsumerState<StoreApp> createState() => _StoreAppState();
}

class _StoreAppState extends ConsumerState<StoreApp> {
  late final GoRouter _router = buildRouter(initialLocation: widget.initialLocation);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    // وصول store/config ⇒ قصّ أي كمية في السلة المحفوظة أكبر من max_line_qty، مع إشعار
    ref.listen<AsyncValue<StoreConfig>>(configProvider, (_, next) {
      final cfg = next.value;
      if (cfg == null) return;
      final trimmed = ref.read(cartProvider.notifier).applyLineCap(cfg.maxLineQty);
      if (trimmed.isEmpty) return;
      rootMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(qtyTrimmedText(ref.read(trProvider), trimmed))));
    });
    return MaterialApp.router(
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      title: AppConfig.appTitle,
      theme: buildTheme(),
      locale: tr.locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: _router,
    );
  }
}
