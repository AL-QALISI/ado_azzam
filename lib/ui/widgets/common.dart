// عناصر مشتركة: صورة الشبكة، حالات التحميل/الخطأ/الفراغ، السعر، الشعار، زر واتساب، شبكة متجاوبة.
import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';

/// تلميحات المطوّر (مثل «ابنِ التطبيق بـ API_ORIGIN وSITE_KEY») تظهر في نسخة التطوير فقط.
/// نسخة الإصدار لا تعرض للعميل أي تفاصيل برمجية. قابلة للتغيير في الاختبارات لتجربة الحالتين.
@visibleForTesting
bool showDevHints = kDebugMode;

/// نص الخطأ للعرض: رسالة الخادم كما هي، وإلا رسالة عامة مترجمة حسب النوع
String errorText(Tr tr, Object e) {
  if (e is ApiException) {
    if (e.message != null && e.message!.trim().isNotEmpty) return e.message!;
    switch (e.kind) {
      case ApiErrorKind.notConfigured:
        // العميل: «المتجر غير متاح حالياً»؛ المطوّر: كيف يربط التطبيق بالخادم (بلا مسارات ملفات)
        return tr.t(showDevHints ? 'err.not_configured_dev' : 'err.not_configured');
      case ApiErrorKind.offline:
        return tr.t('err.offline');
      case ApiErrorKind.timeout:
        return tr.t('err.timeout');
      case ApiErrorKind.badResponse:
        return tr.t('err.bad_response');
      case ApiErrorKind.http:
        if (e.status == 401) return tr.t('err.login_required');
        if (e.status == 429) return tr.t('err.too_many');
        // الحارس: النشاط/الخطة مغلقة أو مفتاح الموقع خاطئ ⇒ رسالة عامة (لا تفاصيل داخلية للعميل)
        if (e.status == 403 || ApiClient.isGuard(e.body, e.status)) return tr.t('err.forbidden');
        if (e.status == 404) return tr.t('err.not_found');
        if (e.status == 503) return tr.t('err.unavailable');
        return tr.t('err.http', {'code': e.status});
    }
  }
  return tr.t('err.unknown');
}

void showSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? kSaleRed : null));
}

class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.fit = BoxFit.cover, this.radius = 0, this.icon = Icons.image_outlined});
  final String? url;
  final BoxFit fit;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ph = Container(
      color: AppColors.surfaceTint,
      alignment: Alignment.center,
      child: Icon(icon, color: AppColors.textMuted, size: 32),
    );
    final u = url;
    final img = (u == null || u.isEmpty)
        ? ph
        : Image.network(
            u,
            fit: fit,
            errorBuilder: (_, _, _) => ph,
            loadingBuilder: (c, child, p) => p == null ? child : ph,
          );
    return radius > 0 ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: img) : img;
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
}

class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.subtitle, this.actionLabel, this.onAction, this.brand = false});
  final IconData icon;

  /// الحالة الفارغة (سلة فارغة، لا نتائج…): رمز الشعار بلون خافت بدل الأيقونة
  final bool brand;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (brand)
                const BrandMark(key: Key('empty-brand-mark'), size: 84, faded: true)
              else
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.07), shape: BoxShape.circle),
                  child: Icon(icon, size: 40, color: cs.primary),
                ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, height: 1.5)),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorView extends ConsumerWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final offline = error is ApiException && (error as ApiException).offline;
    return MessageView(
      icon: offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
      title: offline ? tr.t('err.offline_title') : tr.t('err.title'),
      subtitle: errorText(tr, error),
      actionLabel: onRetry == null ? null : tr.t('common.retry'),
      onAction: onRetry,
    );
  }
}

/// السعر الحالي + القديم مشطوب (أرقام الخادم كما هي)
class PriceTag extends ConsumerWidget {
  const PriceTag({super.key, required this.price, this.compare, this.from = false, this.size = 15});
  final double price;
  final double? compare;
  final bool from;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cur = ref.watch(currencyProvider);
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          from ? tr.t('product.from', {'price': money(price, cur)}) : money(price, cur),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: cs.primary),
        ),
        if (compare != null && compare! > price)
          Text(
            money(compare!, cur),
            style: TextStyle(
              fontSize: size - 3,
              color: AppColors.textMuted,
              decoration: TextDecoration.lineThrough,
            ),
          ),
      ],
    );
  }
}

/// نسبة تكبير خط الجوال مقيسة على نص 14 (تصلح للتكبير غير الخطي في أندرويد 14،
/// حيث تكبر الخطوط الصغيرة أكثر من الكبيرة): 1.0 بالخط العادي.
double textScaleFactorOf(BuildContext context) => MediaQuery.textScalerOf(context).scale(14) / 14;

/// الخط مكبّر بوضوح (> 130%) ⇒ بعض الصفوف تبدّل تخطيطها لتلتف بدل أن تتجاوز
bool isLargeText(BuildContext context) => textScaleFactorOf(context) > 1.3;

/// صف «محتوى يبدأ + عنصر في الطرف» (مبلغ، زر): العنصر بعرضه الطبيعي ملتصقاً بالطرف كما كان،
/// لكن لا يتجاوز [maxFraction] من عرض الصف — مع الخط المكبّر يلتف نصه بدل أن يتجاوز الصف.
/// (لا Flexible بجانب Expanded: ذلك يقسم الصف نصفين فينتقل العنصر لوسطه بالخط العادي.)
class EndRow extends StatelessWidget {
  const EndRow({super.key, required this.start, required this.end, this.maxFraction = 0.6, this.gap = 0});
  final Widget start;
  final Widget end;
  final double maxFraction;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => Row(
          children: [
            Expanded(child: start),
            if (gap > 0) SizedBox(width: gap),
            ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * maxFraction), child: end),
          ],
        ),
      );
}

/// نص صغير تحت السعر: «أقل كمية: 12 قطعة» و/أو «تُباع بمضاعفات 6» (لا يظهر بالقاعدة الافتراضية)
class QtyRuleHint extends ConsumerWidget {
  const QtyRuleHint({super.key, required this.rule, this.fontSize = 13});
  final QtyRule rule;
  final double fontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final parts = [
      if (rule.min > 1) tr.t('product.min_qty', {'n': rule.min}),
      if (rule.step > 1) tr.t('product.qty_step', {'n': rule.step}),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join(' · '),
      key: const Key('qty-rule-hint'),
      style: TextStyle(fontSize: fontSize, color: AppColors.textMuted, fontWeight: FontWeight.w600),
    );
  }
}

/// شريط صغير «البيع بالجملة فقط» (store/config.sale_mode = wholesale) — للعرض فقط
class WholesaleNotice extends ConsumerWidget {
  const WholesaleNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    return Container(
      key: const Key('wholesale-notice'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: kNoticeBg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, size: 18, color: AppColors.textPrimary),
          const SizedBox(width: 8),
          Expanded(child: Text(tr.t('store.wholesale_only'), style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

/// نص الإشعار الواحد لأي تعديل على كمية السلة حسب قواعد البيع (أقل كمية، الخطوة، سقف السطر)
String qtyAdjustedText(Tr tr, List<CartLine> adjusted) =>
    [for (final l in adjusted) tr.t('cart.qty_adjusted', {'name': tr.pick(l.name, l.nameEn), 'n': l.qty})].join('\n');

/// إشعار تعديل كمية أسطر في السلة (بعد تحديث بيانات المنتج أو الإعدادات).
/// showSnack يخفي الإشعار السابق أولاً ⇒ إن عُدّل السطر مرتين متتاليتين يبقى ظاهراً الأخير فقط.
void notifyQtyAdjusted(BuildContext context, Tr tr, List<CartLine> adjusted) {
  if (adjusted.isEmpty || !context.mounted) return;
  showSnack(context, qtyAdjustedText(tr, adjusted));
}

class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.rating, this.size = 14, this.count});
  final double rating;
  final double size;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i ? Icons.star_rounded : (rating >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: AppColors.accent,
          ),
        if (count != null) ...[
          const SizedBox(width: 4),
          Text('($count)', style: TextStyle(fontSize: size - 2, color: AppColors.textMuted)),
        ],
      ],
    );
  }
}

/// رمز شعار الهوية (المهد والنجمة) من assets/branding:
/// الملوّن للخلفيات الفاتحة، والأبيض فوق الأزرق، والخافت للحالات الفارغة.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36, this.onDark = false, this.faded = false});
  final double size;
  final bool onDark;
  final bool faded;

  static const String colorAsset = 'assets/branding/logo_symbol.svg';
  static const String whiteAsset = 'assets/branding/logo_symbol_white.svg';

  @override
  Widget build(BuildContext context) {
    final svg = SvgPicture.asset(
      onDark ? whiteAsset : colorAsset,
      height: size,
      width: size,
      excludeFromSemantics: true,
      // الخافت: الرمز كله بلون ثانوي شفاف (بلا أصفر النجمة)
      colorFilter: faded ? ColorFilter.mode(AppColors.textMuted.withValues(alpha: 0.28), BlendMode.srcIn) : null,
    );
    return SizedBox(width: size, height: size, child: svg);
  }
}

/// شعار المنشأة: الصورة من AppConfig.logoUrl إن ضُبطت، وإلا رمز الهوية (BrandMark)
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 36, this.onDark = false});
  final double size;
  final bool onDark;
  @override
  Widget build(BuildContext context) {
    if (AppConfig.logoUrl.isEmpty) return BrandMark(size: size, onDark: onDark);
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle, border: Border.all(color: cs.secondary, width: 2)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: NetImage(AppConfig.logoUrl, fit: BoxFit.cover, icon: Icons.storefront),
    );
  }
}

/// يفتح محادثة واتساب مع رقم المتجر القادم من الخادم (نص اختياري)
Future<bool> openWhatsApp(String number, String text) async {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return false;
  final uri = Uri.parse('https://wa.me/$digits${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<bool> openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

class WhatsAppFab extends ConsumerWidget {
  const WhatsAppFab({super.key, this.text = '', this.heroTag});
  final String text;
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final number = ref.watch(whatsappProvider);
    if (number.isEmpty) return const SizedBox.shrink(); // صاحب المتجر لم يضبط رقماً ⇒ لا زر
    return FloatingActionButton(
      heroTag: heroTag ?? 'wa',
      backgroundColor: kWhatsAppGreen,
      foregroundColor: Colors.white,
      tooltip: tr.t('wa.chat'),
      onPressed: () async {
        final ok = await openWhatsApp(number, text);
        if (!ok && context.mounted) showSnack(context, tr.t('wa.cannot_open'), error: true);
      },
      child: const Icon(Icons.chat_rounded),
    );
  }
}

/// عدد أعمدة الشبكة حسب العرض (هاتف 360dp ⇒ 2، تابلت ⇒ 3-5)
int gridColumns(double width, {double minTile = 170}) => (width / minTile).floor().clamp(2, 6);

/// غلاف يحدّ عرض المحتوى على الشاشات العريضة
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.max = 1100});
  final Widget child;
  final double max;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: child),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 8, 8),
      child: Row(
        children: [
          Container(width: 4, height: 18, decoration: BoxDecoration(color: cs.secondary, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          if (action != null && onAction != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}
