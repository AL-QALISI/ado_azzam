// جذر التطبيق: السمة + اللغة والاتجاه (RTL للعربية، LTR للإنجليزية) + المسارات.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_config.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'state/providers.dart';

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
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: tr.pick(AppConfig.companyName, AppConfig.companyNameEn),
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
