// السلة: الأسطر محلية (معرفات وكميات)، وكل الأسعار والخصم والتوصيل والإجمالي من store/cart/quote.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/location.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'product_screen.dart' show QtyStepper, hexColor;

QuoteLine? quoteLineFor(Quote? q, CartLine l) {
  if (q == null) return null;
  for (final x in q.lines) {
    if (x.productId != l.productId) continue;
    if (l.variantId == null || x.variantId == l.variantId) return x;
  }
  return null;
}

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final lines = ref.watch(cartProvider);
    final quoteAsync = ref.watch(quoteProvider);
    final cfg = ref.watch(configProvider).value;

    ref.listen<AsyncValue<Quote?>>(quoteProvider, (_, next) {
      final q = next.value;
      if (q == null) return;
      final cart = ref.read(cartProvider.notifier)..syncMax(q.lines);
      // إن أرسل الخادم min_qty/qty_step في أسطر عرض السعر ⇒ تحديث القاعدة ورفع الكمية المخالفة
      notifyQtyAdjusted(context, tr, cart.applyQuoteRules(q.lines));
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(tr.t('cart.title')),
        actions: [
          if (lines.isNotEmpty)
            IconButton(
              tooltip: tr.t('cart.clear'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final ok = await confirmDialog(context, tr, tr.t('cart.clear_confirm'));
                if (ok) {
                  ref.read(cartProvider.notifier).clear();
                  ref.read(couponProvider.notifier).set(null);
                }
              },
            ),
        ],
      ),
      floatingActionButton: lines.isEmpty ? null : const WhatsAppFab(heroTag: 'wa-cart'),
      body: lines.isEmpty
          ? MessageView(
              brand: true,
              icon: Icons.shopping_bag_outlined,
              title: tr.t('cart.empty'),
              subtitle: tr.t('cart.empty_hint'),
              actionLabel: tr.t('cart.browse'),
              onAction: () => context.go('/home'),
            )
          : MaxWidth(
              max: 820,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), // مساحة لزر واتساب العائم
                children: [
                  if (cfg != null && !cfg.canOrder) _Notice(text: tr.t('cart.view_only'), icon: Icons.info_outline_rounded),
                  for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CartLineCard(line: l, quote: quoteAsync.value)),
                  const SizedBox(height: 4),
                  const _CouponBox(),
                  if (cfg?.pickup ?? false) ...[const SizedBox(height: 12), const _TypeSelector()],
                  if (cfg != null &&
                      (quoteAsync.value?.needsLocation(modeNeedsLocation: cfg.needsLocation, hasLocation: ref.watch(locationProvider) != null) ?? false)) ...[
                    const SizedBox(height: 12),
                    const _LocateCard(),
                  ],
                  const SizedBox(height: 12),
                  _Summary(quote: quoteAsync),
                ],
              ),
            ),
      bottomNavigationBar: lines.isEmpty ? null : _CheckoutBar(quote: quoteAsync, config: cfg),
    );
  }
}

Future<bool> confirmDialog(BuildContext context, Tr tr, String text) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr.t('common.cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr.t('common.confirm'))),
      ],
    ),
  );
  return r ?? false;
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.icon});
  final String text;
  final IconData icon;
  static const color = AppColors.textPrimary;
  static const bg = kNoticeBg;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(color: color, fontWeight: FontWeight.w600, height: 1.4))),
          ],
        ),
      );
}

class _CartLineCard extends ConsumerWidget {
  const _CartLineCard({required this.line, required this.quote});
  final CartLine line;
  final Quote? quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cur = ref.watch(currencyProvider);
    final q = quoteLineFor(quote, line);
    final name = q != null ? tr.pick(q.name, q.nameEn) : tr.pick(line.name, line.nameEn);
    final color = q?.color ?? line.color;
    final colorEn = q?.colorEn ?? line.colorEn;
    final size = q?.size ?? line.size;
    final hex = hexColor(q?.colorHex ?? line.colorHex);
    var max = (q?.maxQty ?? line.maxQty) > 0 ? (q?.maxQty ?? line.maxQty) : line.qty;
    // سقف السطر من config.max_line_qty، وسقف الطلب كله من config.max_order_qty (والخادم يتحقق أيضاً)
    final cfg = ref.watch(configProvider).value;
    if (cfg != null) {
      if (cfg.maxLineQty < max) max = cfg.maxLineQty;
      final others = ref.watch(cartCountProvider) - line.qty;
      final room = cfg.maxOrderQty - others;
      if (room < max) max = room < 1 ? 1 : room;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => context.push('/product/${line.productId}'),
              child: SizedBox(width: 78, height: 78, child: NetImage(q?.image ?? line.image, radius: 10)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                      InkWell(
                        key: const Key('line-remove'),
                        // ✕ يحذف بالتأكيد نفسه الذي يطلبه «−» عند أقل كمية
                        onTap: () async {
                          final ok = await confirmDialog(context, tr, tr.t('cart.remove_confirm', {'name': name}));
                          if (ok) ref.read(cartProvider.notifier).remove(line.key);
                        },
                        child: Padding(padding: const EdgeInsets.all(2), child: Icon(Icons.close_rounded, size: 20, color: AppColors.textMuted)),
                      ),
                    ],
                  ),
                  if (size != null || color != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          if (size != null) Text('${tr.t('product.size')}: $size', style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                          if (color != null)
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              if (hex != null)
                                Container(width: 12, height: 12, margin: const EdgeInsetsDirectional.only(end: 4), decoration: BoxDecoration(color: hex, shape: BoxShape.circle, border: Border.all(color: Colors.black26))),
                              Text(tr.pick(color, colorEn), style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                            ]),
                        ],
                      ),
                    ),
                  if (!line.rule.isDefault) Padding(padding: const EdgeInsets.only(top: 2), child: QtyRuleHint(rule: line.rule, fontSize: 12)),
                  // لا كمية مسموحة داخل المخزون وسقف السطر (والخادم لم يرسل خطأ السطر بعد)
                  if (q?.error == null && ref.read(cartProvider.notifier).noAllowedQty(line))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(tr.t('cart.qty_unavailable'), key: const Key('qty-unavailable'), style: const TextStyle(color: kSaleRed, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  if (q?.error != null)
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text(q!.error!, style: const TextStyle(color: kSaleRed, fontSize: 12.5, fontWeight: FontWeight.w600))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      QtyStepper(
                        qty: line.qty,
                        rule: line.rule,
                        max: max < line.qty ? line.qty : max,
                        onChanged: (v) => ref.read(cartProvider.notifier).setQty(line.key, v),
                        // النقص عند أقل كمية ⇒ حذف السطر بعد تأكيد بنافذة التطبيق
                        onMinusAtMin: () async {
                          final ok = await confirmDialog(context, tr, tr.t('cart.remove_confirm', {'name': name}));
                          if (ok) ref.read(cartProvider.notifier).remove(line.key);
                        },
                      ),
                      const SizedBox(width: 8),
                      if (q != null)
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(money(q.lineTotal, cur), style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
                                if (q.qty > 1) Text('${q.qty} × ${money(q.unitPrice, cur)}', style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                              ],
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CouponBox extends ConsumerStatefulWidget {
  const _CouponBox();
  @override
  ConsumerState<_CouponBox> createState() => _CouponBoxState();
}

class _CouponBoxState extends ConsumerState<_CouponBox> {
  late final _c = TextEditingController(text: ref.read(couponProvider) ?? '');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final applied = ref.watch(couponProvider);
    final info = ref.watch(quoteProvider).value?.coupon;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.t('coupon.title'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('coupon-field'),
                    controller: _c,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.characters,
                    enabled: applied == null,
                    decoration: InputDecoration(counterText: '', hintText: tr.t('coupon.hint'), prefixIcon: const Icon(Icons.local_offer_outlined)),
                  ),
                ),
                const SizedBox(width: 8),
                applied == null
                    ? FilledButton(
                        key: const Key('coupon-apply'),
                        onPressed: () {
                          final v = _c.text.trim();
                          if (v.isNotEmpty) ref.read(couponProvider.notifier).set(v);
                        },
                        child: Text(tr.t('coupon.apply')),
                      )
                    : OutlinedButton(
                        onPressed: () {
                          ref.read(couponProvider.notifier).set(null);
                          _c.clear();
                        },
                        child: Text(tr.t('coupon.remove')),
                      ),
              ],
            ),
            if (applied != null && info != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  info.ok ? tr.t('coupon.applied', {'code': info.code}) : (info.error ?? tr.t('coupon.invalid')),
                  style: TextStyle(color: info.ok ? kSuccess : kSaleRed, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TypeSelector extends ConsumerWidget {
  const _TypeSelector();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final type = ref.watch(orderTypeProvider);
    return SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'delivery', icon: const Icon(Icons.local_shipping_outlined), label: Text(tr.t('type.delivery'))),
        ButtonSegment(value: 'pickup', icon: const Icon(Icons.store_mall_directory_outlined), label: Text(tr.t('type.pickup'))),
      ],
      selected: {type},
      onSelectionChanged: (s) => ref.read(orderTypeProvider.notifier).set(s.first),
    );
  }
}

/// ملخّص المبالغ من الخادم (يُستعمل في السلة وإتمام الطلب)
class QuoteSummary extends ConsumerWidget {
  const QuoteSummary({super.key, required this.quote});
  final Quote quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final q = quote;
    final cur = q.currency.isNotEmpty ? q.currency : ref.watch(currencyProvider);
    Widget row(String k, String v, {bool bold = false, Color? color, Key? key}) {
      final ks = TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 16 : 14);
      final vs = TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600, fontSize: bold ? 17 : 14, color: color);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: LayoutBuilder(builder: (context, box) {
          // يتسع البند والمبلغ في سطر واحد (دائماً بالخط العادي) ⇒ الصف كما كان: المبلغ ملتصق بالطرف.
          // لا يتسعان (خط مكبّر) ⇒ البند في سطره كاملاً، والمبلغ تحته في الطرف — بلا قص ولا التفاف داخل الكلمة.
          final scaler = MediaQuery.textScalerOf(context);
          final dir = Directionality.of(context);
          double w(String t, TextStyle st) => (TextPainter(text: TextSpan(text: t, style: st), textDirection: dir, textScaler: scaler, maxLines: 1)..layout()).width;
          final fits = w(k, DefaultTextStyle.of(context).style.merge(ks)) + w(v, DefaultTextStyle.of(context).style.merge(vs)) + 12 <= box.maxWidth;
          final value = Text(v, key: key, textAlign: TextAlign.end, style: vs);
          if (fits) return Row(children: [Expanded(child: Text(k, style: ks)), value]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Text(k, style: ks), Align(alignment: AlignmentDirectional.centerEnd, child: value)],
          );
        }),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(tr.t('summary.subtotal'), money(q.subtotal, cur), key: const Key('sum-subtotal')),
        if (q.discount > 0)
          row(
            q.coupon?.code != null ? tr.t('summary.discount_code', {'code': q.coupon!.code}) : tr.t('summary.discount'),
            '-${money(q.discount, cur)}',
            color: kSuccess,
            key: const Key('sum-discount'),
          ),
        if (q.type == 'delivery')
          row(tr.t('summary.delivery'), q.freeDelivery || q.deliveryFee == 0 ? tr.t('summary.free') : money(q.deliveryFee, cur), key: const Key('sum-delivery')),
        const Divider(height: 16),
        row(tr.t('summary.total'), money(q.total, cur), bold: true, color: Theme.of(context).colorScheme.primary, key: const Key('sum-total')),
        if (q.vatIncluded > 0)
          Text(
            tr.t('summary.vat_included', {'rate': _rate(q.vatRate), 'amount': money(q.vatIncluded, cur)}),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
      ],
    );
  }

  static String _rate(double r) => r == r.roundToDouble() ? '${r.toInt()}' : '$r';
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.quote});
  final AsyncValue<Quote?> quote;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final q = quote.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: quote.hasError && q == null
            ? Column(children: [
                Text(errorText(tr, quote.error!), style: const TextStyle(color: kSaleRed)),
                TextButton(onPressed: () => ref.invalidate(quoteProvider), child: Text(tr.t('common.retry'))),
              ])
            : q == null
                ? const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final e in q.errors)
                        if (!q.lines.any((l) => l.error == e) && q.coupon?.error != e)
                          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $e', style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600))),
                      QuoteSummary(quote: q),
                      if (quote.isLoading) const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator(minHeight: 2)),
                    ],
                  ),
      ),
    );
  }
}

class _CheckoutBar extends ConsumerWidget {
  const _CheckoutBar({required this.quote, required this.config});
  final AsyncValue<Quote?> quote;
  final StoreConfig? config;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cur = ref.watch(currencyProvider);
    final q = quote.value;
    final channelsOn = config == null || config!.appOrders || config!.whatsappOrders;
    // «حدّد موقعك» وحده لا يعطّل إتمام الطلب: العميل يحدّده في شاشة الإتمام (أو بعنوانه المحفوظ)
    final locOnly = q != null && config != null && q.needsLocation(modeNeedsLocation: config!.needsLocation, hasLocation: ref.watch(locationProvider) != null);
    final can = q != null && (q.ok || locOnly) && !quote.isLoading && (config?.canOrder ?? true) && channelsOn;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: kBorder))),
        // الزر ملتصق بالطرف كما كان، ومع الخط المكبّر لا يتجاوز 60% من الصف ويلتف نصه
        child: EndRow(
          start: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr.t('summary.total'), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              Text(q == null ? '—' : money(q.total, q.currency.isNotEmpty ? q.currency : cur), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ],
          ),
          end: config != null && !config!.canOrder
              ? Text(tr.t('cart.view_only_short'), key: const Key('view-only'), textAlign: TextAlign.end, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700))
              : FilledButton.icon(
                  key: const Key('checkout-btn'),
                  onPressed: can ? () => context.push('/checkout') : null,
                  icon: const Icon(Icons.lock_outline_rounded, size: 18),
                  label: Text(!channelsOn ? tr.t('cart.ordering_off') : tr.t('cart.checkout'), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                ),
        ),
      ),
    );
  }
}

/// وضع «التوصيل القائم»: الخادم يحتاج موقع العميل لحساب الرسوم والنطاق
class _LocateCard extends ConsumerStatefulWidget {
  const _LocateCard();
  @override
  ConsumerState<_LocateCard> createState() => _LocateCardState();
}

class _LocateCardState extends ConsumerState<_LocateCard> {
  bool _busy = false;

  Future<void> _locate() async {
    final tr = ref.read(trProvider);
    setState(() => _busy = true);
    final r = await currentLocation();
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.ok) {
      ref.read(locationProvider.notifier).set((r.lat!, r.lng!)); // ⇒ عرض سعر جديد بالإحداثيات
    } else {
      showSnack(context, tr.t(locationFailureKey(r.failure!)), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    return Card(
      key: const Key('locate-card'),
      color: AppColors.surfaceTint,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr.t('cart.need_location'), style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('cart-locate'),
              onPressed: _busy ? null : _locate,
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location_rounded),
              label: Text(tr.t('checkout.use_location')),
            ),
          ],
        ),
      ),
    );
  }
}
