// =====================================================================
// إعداد المنشأة — الملف الوحيد الذي يتغيّر عند نسخ التطبيق لعميل جديد.
// ---------------------------------------------------------------------
// كيف يعرف الخادم أن هذا تطبيق «أبو عزام»؟ من «مفتاح الموقع» siteKey وحده:
//   لوحة إدارة المنشأة ← تصميم المواقع ← ربط موقع مخصص ← «مفتاح الموقع» (يبدأ بـ zs_).
// الخادم (SiteApiAccess) يحدّد المنشأة من المفتاح، فلا يُرسل tenant_id مع الطلبات أبداً
// (إرساله من التطبيق ثغرة: أي أحد يغيّره فيرى بيانات منشأة أخرى).
//
// تغيير الخادم والمفتاح بلا تعديل الملف (وقت التشغيل أو البناء):
//   flutter run --dart-define=API_ORIGIN=http://192.168.1.10:8000 --dart-define=SITE_KEY=zs_xxx
//   flutter build apk --release --dart-define=API_ORIGIN=https://app.zajelsoftai.com --dart-define=SITE_KEY=zs_xxx
//
// لا أسرار هنا: مفتاح الموقع علني بطبيعته (يستعمله موقع المنشأة نفسه في المتصفح).
// بعد تغيير أي قيمة: أوقف التطبيق وشغّله من جديد — Hot Reload لا يكفي.
// =====================================================================
import 'dart:ui' show Color;

class AppConfig {
  AppConfig._();

  /// أصل الخادم (بلا / في آخره). المحلي مثلاً: http://192.168.1.10:8000
  static const String apiOrigin = String.fromEnvironment(
    'API_ORIGIN',
    defaultValue: 'https://app.zajelsoftai.com',
  );

  /// مفتاح موقع المنشأة (zs_...). فارغ ⇒ يعرض التطبيق رسالة «غير مربوط بالخادم».
  static const String siteKey = String.fromEnvironment('SITE_KEY', defaultValue: '');

  /// قاعدة الـAPI: {apiOrigin}/api/v1/s/{siteKey}  ← ثم store/... و customer/...
  static String get apiBase {
    final origin = apiOrigin.trim().replaceAll(RegExp(r'/+$'), '');
    return '$origin/api/v1/s/${siteKey.trim()}';
  }

  static bool get isConfigured => siteKey.trim().isNotEmpty && apiOrigin.trim().isNotEmpty;

  /// للتوثيق والتمييز فقط (لا يُرسل للخادم — المنشأة تُعرف من siteKey).
  static const String tenantId = 'abu_azzam';

  /// اسم المنشأة في الشريط العلوي وعنوان التطبيق
  static const String companyName = 'أبو عزام للتجارة';
  static const String companyNameEn = 'Abu Azzam For Trading';

  /// رقم واتساب المنشأة (زر واتساب العائم و«اسأل عبر واتساب»).
  /// ملاحظة: رابط «إرسال الطلب عبر واتساب» يبنيه الخادم من رقم «إعدادات المتجر» في اللوحة.
  static const String whatsappNumber = String.fromEnvironment(
    'WHATSAPP',
    defaultValue: '+967777148413',
  );

  /// اللون الأساسي (كحلي غامق)
  static const Color primaryColor = Color(0xFF0A1A5E);

  /// لون مميّز ثانوي (الشارات وأزرار الإجراء الثانوية)
  static const Color accentColor = Color(0xFFF2A900);

  /// رابط شعار المنشأة (اختياري). فارغ ⇒ يظهر حرفها الأول في دائرة.
  static const String logoUrl = String.fromEnvironment('LOGO_URL', defaultValue: '');

  /// مهلة أي اتصال بالخادم
  static const Duration apiTimeout = Duration(seconds: 20);
}
