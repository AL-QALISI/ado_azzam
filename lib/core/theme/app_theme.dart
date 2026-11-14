import 'package:flutter/material.dart';

// الخط: Cairo محزوم محلياً في assets/fonts (pubspec.yaml) بدل google_fonts،
// حتى يظهر من أول تشغيل وبلا إنترنت. الوزن 800 يقع على Cairo-Bold (أقرب وزن محزوم).

/// ألوان هوية "أبو عزام للتجارة | Abo Azzam"
class AppColors {
  AppColors._();
  static const primary = Color(0xFF2B74A8); // أزرق سماوي - اللون الأساسي
  static const primaryDark = Color(0xFF1F5A85); // للحالات المضغوطة والشريط العلوي الداكن
  static const accent = Color(0xFFF6C453); // أصفر شمسي - التمييز والعروض
  static const mint = Color(0xFFBFE3D0); // أخضر نعناعي - بطاقات وخلفيات هادئة
  static const background = Color(0xFFFFF8EC); // كريمي - خلفية التطبيق
  static const surface = Color(0xFFFFFFFF); // أبيض - البطاقات
  static const surfaceTint = Color(0xFFEAF4FA); // أزرق فاتح جداً - حقول وأقسام
  static const textPrimary = Color(0xFF1F3A56); // كحلي - النص الأساسي
  static const textMuted = Color(0xFF5B7389); // رمادي مزرق - نص ثانوي
  static const error = Color(0xFFC0392B);
  static const success = Color(0xFF2E8B67);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: AppColors.textPrimary, // نص كحلي فوق الأصفر وليس أبيض
    tertiary: AppColors.mint,
    onTertiary: AppColors.textPrimary,
    error: AppColors.error,
    onError: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Cairo');
  final textTheme = base.textTheme.apply(
    fontFamily: 'Cairo',
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: textTheme.titleLarge
          ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent, // زر العروض / الإجراء المميز
        foregroundColor: AppColors.textPrimary,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3EDF3)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceTint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.mint,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.surfaceTint,
      selectedColor: AppColors.mint,
    ),
  );
}
