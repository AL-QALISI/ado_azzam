// سمة التطبيق: هوية «أبو عزام» من lib/core/theme/app_theme.dart (AppColors + buildAppTheme)،
// مع إبقاء مقاسات الشاشات الحالية (الأزرار والبطاقات والحقول) حتى لا يتغيّر تخطيط أي شاشة.
// القاعدة: النص الأبيض فوق الأزرق الأساسي فقط، وفوق الأصفر نص كحلي (AppColors.textPrimary).
import 'package:flutter/material.dart';

import 'theme/app_theme.dart';

export 'theme/app_theme.dart' show AppColors;

/// لون واتساب الرسمي (زر المحادثة فقط — ليس من ألوان الهوية)
const Color kWhatsAppGreen = Color(0xFF1FA855);

/// الأخطاء والتنبيهات الحمراء ونفاد الكمية
const Color kSaleRed = AppColors.error;

/// خلفية رسالة الخطأ
const Color kErrorBg = Color(0xFFFBE9E7);

/// علامات النجاح (تم الطلب، تحديد الموقع، الدفع الآمن)
const Color kSuccess = AppColors.success;

/// حدود البطاقات والحقول والفواصل
const Color kBorder = Color(0xFFE3EDF3);

/// حدود أوضح (دوائر الألوان، النقاط غير النشطة، خطوات التتبع القادمة)
const Color kBorderStrong = Color(0xFFC9D6E0);

/// خلفية التنبيه (أصفر الهوية مخففاً) — النص فوقها كحلي
const Color kNoticeBg = Color(0xFFFDF0CC);

ThemeData buildTheme() {
  final brand = buildAppTheme();
  final cs = brand.colorScheme;
  const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
  const buttonText = TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700, fontSize: 15);

  return brand.copyWith(
    colorScheme: cs.copyWith(
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.background,
      surfaceContainer: AppColors.surfaceTint,
      onSurfaceVariant: AppColors.textMuted,
      outline: kBorderStrong,
      outlineVariant: kBorder,
    ),
    appBarTheme: brand.appBarTheme.copyWith(
      centerTitle: false, // كما كان قبل الهوية: العنوان في بداية الشريط
      titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
    ),
    // مقاسات الأزرار كما كانت (48×48) — Size.fromHeight يمدّ الزر بعرض لا نهائي فيكسر الصفوف
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent, // الإجراء المميز: أصفر ونص كحلي
        foregroundColor: AppColors.textPrimary,
        disabledBackgroundColor: kBorder,
        disabledForegroundColor: AppColors.textMuted,
        minimumSize: const Size(48, 48),
        // حدّ رفيع بالأزرق الداكن يفصل الأصفر عن الخلفية الكريمية (تباينهما وحدهما 1.54)
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: Color(0x401F5A85)),
        ),
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: kBorderStrong),
        minimumSize: const Size(48, 48),
        shape: buttonShape,
        textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600)),
    ),
    cardTheme: brand.cardTheme.copyWith(margin: EdgeInsets.zero),
    inputDecorationTheme: brand.inputDecorationTheme.copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.error)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.error, width: 1.5)),
      hintStyle: const TextStyle(color: AppColors.textMuted),
    ),
    chipTheme: brand.chipTheme.copyWith(
      labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: AppColors.textPrimary),
      side: const BorderSide(color: kBorder),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    navigationBarTheme: brand.navigationBarTheme.copyWith(
      height: 66,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.textPrimary : AppColors.textMuted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textMuted,
        ),
      ),
    ),
    tabBarTheme: const TabBarThemeData(indicatorColor: AppColors.accent),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: AppColors.textPrimary),
    dividerTheme: const DividerThemeData(color: kBorder),
  );
}
