// الهوية البصرية «أبو عزام للتجارة | Abo Azzam»: الأصول محزومة، وألوان السمة، وأماكن ظهور الشعار.
import 'package:abu_azzam/core/app_config.dart';
import 'package:abu_azzam/core/theme.dart';
import 'package:abu_azzam/ui/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  test('أصول الهوية معلنة في pubspec ومحزومة', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
      manifest.listAssets(),
      containsAll([
        'assets/branding/logo_symbol.svg',
        'assets/branding/logo_symbol_white.svg',
        'assets/branding/app_icon.png',
        'assets/branding/splash_logo.png',
      ]),
    );
  });

  test('السمة: أزرق أساسي ونص أبيض فوقه، وأصفر بنص كحلي، وخلفية كريمية، وخط Cairo', () {
    final t = buildTheme();
    expect(t.colorScheme.primary, const Color(0xFF2B74A8));
    expect(t.colorScheme.onPrimary, Colors.white);
    expect(t.colorScheme.secondary, const Color(0xFFF6C453));
    expect(t.colorScheme.onSecondary, const Color(0xFF1F3A56));
    expect(t.scaffoldBackgroundColor, const Color(0xFFFFF8EC));
    expect(t.textTheme.bodyMedium?.fontFamily, 'Cairo');
    expect(t.appBarTheme.backgroundColor, AppColors.primary);
    expect(t.filledButtonTheme.style?.foregroundColor?.resolve({}), AppColors.textPrimary);
    // مقاس الزر لا يمدّه بعرض لا نهائي (يكسر الصفوف)
    expect(t.filledButtonTheme.style?.minimumSize?.resolve({})?.width, isNot(double.infinity));
    expect(AppConfig.appTitle, 'ابو عزام للتجارة | Abo Azzam');
    // ملاحظات المراجعة: العنوان غير موسّط، وحدّ أحمر للحقل الخاطئ، وحدّ رفيع يفصل الزر الأصفر عن الكريمي
    expect(t.appBarTheme.centerTitle, isFalse);
    expect((t.inputDecorationTheme.errorBorder as OutlineInputBorder).borderSide.color, AppColors.error);
    expect((t.inputDecorationTheme.focusedErrorBorder as OutlineInputBorder).borderSide.color, AppColors.error);
    final shape = t.filledButtonTheme.style?.shape?.resolve({}) as RoundedRectangleBorder;
    expect(shape.side.style, BorderStyle.solid);
  });

  testWidgets('الشريط العلوي: الرمز الأبيض مع اسم المتجر', (tester) async {
    await pumpStoreApp(tester, lang: 'ar');
    final svg = tester.widget<SvgPicture>(find.descendant(of: find.byType(BrandMark), matching: find.byType(SvgPicture)).first);
    expect((svg.bytesLoader as SvgAssetLoader).assetName, BrandMark.whiteAsset);
    expect(find.text('أبو عزام للتجارة'), findsOneWidget);
  });

  testWidgets('شاشة الدخول: الشعار الملوّن ثم «أبو عزام» و«للتجارة والصناعة»', (tester) async {
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/login');
    final svg = tester.widget<SvgPicture>(find.descendant(of: find.byType(BrandMark), matching: find.byType(SvgPicture)));
    expect((svg.bytesLoader as SvgAssetLoader).assetName, BrandMark.colorAsset);
    expect(svg.height, 96);
    final name = tester.widget<Text>(find.byKey(const Key('login-brand-name')));
    expect(name.data, 'أبو عزام');
    expect(name.style?.color, AppColors.primary);
    expect(name.style?.fontWeight, FontWeight.w800);
    expect(find.text('للتجارة والصناعة'), findsOneWidget);
  });

  testWidgets('شاشة الدخول بالإنجليزية: الاسم مترجم والاتجاه LTR', (tester) async {
    await pumpStoreApp(tester, lang: 'en', initialLocation: '/login');
    expect(find.text('Abo Azzam'), findsOneWidget);
    expect(find.text('Trading & Manufacturing'), findsOneWidget);
    expect(directionOf(tester, find.text('Abo Azzam')), TextDirection.ltr);
  });

  testWidgets('السلة الفارغة: رمز الشعار الخافت بدل الأيقونة', (tester) async {
    await pumpStoreApp(tester, lang: 'ar', initialLocation: '/cart');
    expect(find.byKey(const Key('empty-brand-mark')), findsOneWidget);
    expect(find.byIcon(Icons.shopping_bag_outlined), findsNothing);
  });
}
