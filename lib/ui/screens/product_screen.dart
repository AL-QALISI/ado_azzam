// تفاصيل المنتج: الصور، اختيار اللون والمقاس (مطابقة المتغير من الخادم)، الكمية بحدّ المتوفر،
// الإضافة للسلة، «اسأل عبر واتساب»، الوصف، والتقييمات.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

Color? hexColor(String? hex) {
  if (hex == null) return null;
  var h = hex.replaceAll('#', '').trim();
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

class ProductScreen extends ConsumerWidget {
  const ProductScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final async = ref.watch(productProvider(id));
    // بيانات المنتج الأحدث ⇒ قاعدة الكمية لأسطره في السلة المحفوظة (رفع المخالف لأقرب كمية مسموحة + إشعار)
    ref.listen<AsyncValue<ProductDetail>>(productProvider(id), (_, next) {
      final p = next.value;
      if (p == null) return;
      notifyQtyAdjusted(context, ref.read(trProvider), ref.read(cartProvider.notifier).applyProductRules(p));
    });
    return async.when(
      skipLoadingOnRefresh: false,
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(productProvider(id)))),
      data: (p) => _ProductView(product: p, tr: tr),
    );
  }
}

class _ProductView extends ConsumerStatefulWidget {
  const _ProductView({required this.product, required this.tr});
  final ProductDetail product;
  final Tr tr;
  @override
  ConsumerState<_ProductView> createState() => _ProductViewState();
}

class _ProductViewState extends ConsumerState<_ProductView> {
  String? _size;
  String? _color;
  int _qty = 1;

  ProductDetail get p => widget.product;

  @override
  void initState() {
    super.initState();
    // اختيار تلقائي حين لا يوجد إلا خيار واحد
    if (p.sizes.length == 1) _size = p.sizes.first;
    if (p.colors.length == 1) _color = p.colors.first.name;
    _qty = _rule.min; // العداد يبدأ من أقل كمية للشراء
  }

  Variant? get _variant => p.match(_size, _color);

  /// قاعدة الكمية للاختيار الحالي (المتغيّر إن كانت له قاعدة، وإلا المنتج)
  QtyRule get _rule => p.ruleFor(_variant);

  int get _maxQty {
    final cfg = ref.read(configProvider).value;
    final v = _variant;
    final lineCap = cfg?.maxLineQty ?? kDefaultMaxLineQty;
    if (v == null) return lineCap;
    return v.maxQty.clamp(0, lineCap);
  }

  /// المتغيّر متوفر لكن لا توجد كمية مسموحة داخل مخزونه وسقف السطر (مثلاً أقل كمية 12 والمتوفر 5)
  bool get _belowMin {
    final v = _variant;
    final soldOut = !p.card.inStock || (v != null && !v.available);
    if (soldOut || (p.variants.isNotEmpty && v == null)) return false;
    return _maxQty > 0 && _rule.maxWithin(_maxQty) == null;
  }

  void _add() {
    final tr = ref.read(trProvider);
    final needsChoice = p.variants.isNotEmpty && _variant == null;
    if (needsChoice) {
      showSnack(context, tr.t('product.choose_options'), error: true);
      return;
    }
    final v = _variant;
    if (v != null && !v.available) {
      showSnack(context, tr.t('product.out_of_stock'), error: true);
      return;
    }
    final cart = ref.read(cartProvider.notifier);
    final before = cart.qtyOf('${p.id}:${v?.id ?? 0}');
    final after = cart.add(CartLine(
          productId: p.id,
          variantId: v?.id,
          qty: _qty,
          name: p.card.name,
          nameEn: p.card.nameEn,
          image: p.gallery.isEmpty ? null : p.gallery.first,
          size: v?.size,
          color: v?.color,
          colorEn: v?.colorEn,
          colorHex: v?.colorHex,
          maxQty: v?.maxQty ?? _maxQty,
          minQty: _rule.min,
          qtyStep: _rule.step,
          variantRule: p.variantHasRule(v?.id),
        ));
    // السطر موجود ولم تتغير كميته ⇒ بلغ أعلى كمية مسموحة (المخزون أو سقف السطر)
    final maxed = before > 0 && after == before;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(tr.t(maxed ? 'product.max_reached' : 'product.added')),
        action: SnackBarAction(label: tr.t('product.view_cart'), onPressed: () => context.go('/cart')),
      ));
  }

  String _askText(Tr tr) {
    final cur = ref.read(currencyProvider);
    final v = _variant;
    final price = v?.price ?? p.card.price;
    final parts = <String>[
      tr.t('wa.ask_intro'),
      '${tr.pick(p.card.name, p.card.nameEn)} — ${money(price, cur)}',
      if (v?.size != null) '${tr.t('product.size')}: ${v!.size}',
      if (v?.color != null) '${tr.t('product.color')}: ${tr.pick(v!.color!, v.colorEn)}',
      if (p.sku != null) 'SKU: ${p.sku}',
    ];
    return parts.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final cfg = ref.watch(configProvider).value;
    final v = _variant;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final gallery = _Gallery(images: p.gallery);
    final info = _info(tr, cfg, v);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr.pick(p.card.name, p.card.nameEn), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: tr.pick('تحديث المنتج', 'Refresh product'),
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(productProvider(p.id)),
          ),
          Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: FavoriteButton(productId: p.id)),
        ],
      ),
      floatingActionButton: WhatsAppFab(heroTag: 'wa-product', text: _askText(tr)),
      body: wide
          ? MaxWidth(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Padding(padding: const EdgeInsets.all(16), child: gallery)),
                  Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(8, 16, 16, 100), children: info)),
                ],
              ),
            )
          : ListView(padding: const EdgeInsets.only(bottom: 100), children: [gallery, Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: info))]),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: kBorder))),
          child: Row(
            children: [
              _QtyStepper(
                key: const Key('product-qty'),
                qty: _qty,
                rule: _rule,
                max: _maxQty <= 0 ? 1 : _maxQty,
                onChanged: (q) => setState(() => _qty = q),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('add-to-cart'),
                  onPressed: (!p.card.inStock || (v != null && !v.available) || _belowMin) ? null : _add,
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(!p.card.inStock || (v != null && !v.available) ? tr.t('product.out_of_stock') : tr.t('product.add_to_cart')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _info(Tr tr, StoreConfig? cfg, Variant? v) {
    final desc = p.description == null ? null : tr.pick(p.description!, p.descriptionEn);
    final rule = _rule;
    return [
      if (cfg?.wholesaleOnly ?? false) const Padding(padding: EdgeInsets.only(bottom: 10), child: WholesaleNotice()),
      if (p.card.brand != null)
        Text(tr.pick(p.card.brand!.name, p.card.brand!.nameEn), style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
      Text(tr.pick(p.card.name, p.card.nameEn), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.35)),
      const SizedBox(height: 6),
      StockQuantity(p.card),
      if (p.card.ratingCount > 0) StarsRow(rating: p.card.rating, count: p.card.ratingCount, size: 16),
      const SizedBox(height: 8),
      v != null
          ? PriceTag(price: v.price, compare: v.comparePrice, size: 20)
          : PriceTag(price: p.card.price, compare: p.card.comparePrice, from: p.variants.length > 1, size: 20),
      if (!rule.isDefault) Padding(padding: const EdgeInsets.only(top: 4), child: QtyRuleHint(rule: rule)),
      if (_belowMin)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            tr.t('product.below_min', {'stock': _maxQty, 'min': rule.min}),
            key: const Key('below-min'),
            style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600),
          ),
        ),
      if (v != null && v.available && v.maxQty > 0 && v.maxQty <= 5)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(tr.t('product.only_left', {'n': v.maxQty}), style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600)),
        ),
      if (p.colors.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('${tr.t('product.color')}${_color == null ? '' : ': ${_colorLabel(tr)}'}', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in p.colors)
              _ColorSwatch(
                color: c,
                label: tr.pick(c.name, c.nameEn),
                selected: _color == c.name,
                available: p.colorAvailable(c.name, _size),
                onTap: () => setState(() {
                  _color = _color == c.name ? null : c.name;
                  _qty = _rule.min;
                }),
              ),
          ],
        ),
      ],
      if (p.sizes.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(tr.t('product.size'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in p.sizes)
              ChoiceChip(
                key: Key('size-$s'),
                label: Text(s),
                selected: _size == s,
                onSelected: p.sizeAvailable(s, _color)
                    ? (_) => setState(() {
                          _size = _size == s ? null : s;
                          _qty = _rule.min;
                        })
                    : null,
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      if (ref.watch(whatsappProvider).isNotEmpty)
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: kWhatsAppGreen, side: const BorderSide(color: kWhatsAppGreen)),
        onPressed: () async {
          final ok = await openWhatsApp(ref.read(whatsappProvider), _askText(tr));
          if (!ok && mounted) showSnack(context, tr.t('wa.cannot_open'), error: true);
        },
        icon: const Icon(Icons.chat_rounded),
        label: Text(tr.t('wa.ask')),
      ),
      if (desc != null && desc.trim().isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(tr.t('product.details'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(desc, style: const TextStyle(height: 1.7, color: AppColors.textPrimary)),
      ],
      if (p.categoryName != null || p.sku != null) ...[
        const SizedBox(height: 12),
        if (p.categoryName != null)
          Text('${tr.t('product.category')}: ${tr.pick(p.categoryName!, p.categoryNameEn)}', style: const TextStyle(color: AppColors.textMuted)),
        if ((v?.sku ?? p.sku) != null) Text('SKU: ${v?.sku ?? p.sku}', style: const TextStyle(color: AppColors.textMuted)),
      ],
      if (cfg?.reviews ?? true) ...[
        const SizedBox(height: 20),
        _ReviewsSection(product: p),
      ],
    ];
  }

  String _colorLabel(Tr tr) {
    final c = p.colors.where((c) => c.name == _color).firstOrNull;
    return c == null ? (_color ?? '') : tr.pick(c.name, c.nameEn);
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images});
  final List<String> images;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final _pc = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images.isEmpty ? <String?>[null] : widget.images;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            color: AppColors.surface,
            child: PageView.builder(
              controller: _pc,
              itemCount: imgs.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) => NetImage(imgs[i], fit: BoxFit.contain),
            ),
          ),
        ),
        if (imgs.length > 1)
          SizedBox(
            height: 70,
            child: ListView.separated(
              padding: const EdgeInsets.all(8),
              scrollDirection: Axis.horizontal,
              itemCount: imgs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _pc.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                child: Container(
                  width: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: i == _i ? Theme.of(context).colorScheme.primary : kBorder, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: NetImage(imgs[i]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.color, required this.label, required this.selected, required this.available, required this.onTap});
  final ColorOption color;
  final String label;
  final bool selected;
  final bool available;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = hexColor(color.hex) ?? const Color(0xFFCCCCCC);
    return Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: available ? onTap : null,
        child: Opacity(
          opacity: available ? 1 : 0.35,
          child: Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? cs.primary : kBorderStrong, width: selected ? 2.5 : 1)),
            child: Container(
              decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.black12)),
              child: selected ? Icon(Icons.check_rounded, size: 18, color: c.computeLuminance() > 0.5 ? Colors.black : Colors.white) : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// عدّاد الكمية بقاعدة [rule]: يزيد وينقص بالخطوة، ولا ينزل تحت أقل كمية.
/// عند أقل كمية: زر النقص معطّل، إلا إن مُرِّر [onMinusAtMin] (السلة: حذف السطر بعد التأكيد).
class _QtyStepper extends StatelessWidget {
  const _QtyStepper({super.key, required this.qty, required this.max, required this.onChanged, this.rule = QtyRule.none, this.onMinusAtMin, this.compact = false});
  final int qty;
  final int max;
  final QtyRule rule;
  final ValueChanged<int> onChanged;
  final VoidCallback? onMinusAtMin;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final size = compact ? 34.0 : 44.0;
    final atMin = qty <= rule.min;
    final next = rule.next(qty);
    return Container(
      decoration: BoxDecoration(border: Border.all(color: kBorder), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: IconButton(
              key: const Key('qty-minus'),
              padding: EdgeInsets.zero,
              onPressed: !atMin ? () => onChanged(rule.prev(qty)) : onMinusAtMin,
              icon: Icon(atMin && onMinusAtMin != null ? Icons.delete_outline_rounded : Icons.remove_rounded),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 30),
            child: Text('$qty', key: const Key('qty-value'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          SizedBox(
            width: size,
            height: size,
            child: IconButton(key: const Key('qty-plus'), padding: EdgeInsets.zero, onPressed: next <= max ? () => onChanged(next) : null, icon: const Icon(Icons.add_rounded)),
          ),
        ],
      ),
    );
  }
}

/// عدّاد الكمية (يُستعمل في السلة أيضاً)
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.qty, required this.max, required this.onChanged, this.rule = QtyRule.none, this.onMinusAtMin});
  final int qty;
  final int max;
  final QtyRule rule;
  final ValueChanged<int> onChanged;
  final VoidCallback? onMinusAtMin;
  @override
  Widget build(BuildContext context) => _QtyStepper(qty: qty, max: max, rule: rule, onChanged: onChanged, onMinusAtMin: onMinusAtMin, compact: true);
}

class _ReviewsSection extends ConsumerStatefulWidget {
  const _ReviewsSection({required this.product});
  final ProductDetail product;
  @override
  ConsumerState<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends ConsumerState<_ReviewsSection> {
  late List<Review> _reviews = widget.product.reviews;
  PageMeta? _meta;
  bool _loading = false;

  Future<void> _more() async {
    setState(() => _loading = true);
    try {
      final next = (_meta?.page ?? 0) + 1;
      final (list, meta) = await ref.read(storeApiProvider).reviews(widget.product.id, page: next);
      if (!mounted) return;
      setState(() {
        _reviews = next == 1 ? list : [..._reviews, ...list];
        _meta = meta;
      });
    } catch (e) {
      if (mounted) showSnack(context, errorText(ref.read(trProvider), e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _write() async {
    final tr = ref.read(trProvider);
    if (!ref.read(sessionProvider).loggedIn) {
      showSnack(context, tr.t('review.login_required'));
      context.push('/login');
      return;
    }
    final msg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(productId: widget.product.id),
    );
    if (msg != null && mounted) showSnack(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final p = widget.product;
    final total = p.ratingBreakdown.values.fold<int>(0, (s, n) => s + n);
    final canMore = _meta == null ? p.card.ratingCount > _reviews.length : _meta!.hasMore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // الزر ملتصق بالطرف كما كان، ومع الخط المكبّر لا يتجاوز 55% من الصف ويلتف نصه
            Expanded(
              child: EndRow(
                maxFraction: 0.55,
                start: Text(tr.t('review.title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                end: TextButton.icon(
                  key: const Key('review-write'),
                  onPressed: _write,
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: Text(tr.t('review.write'), maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ],
        ),
        if (total > 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Column(
                    children: [
                      Text(p.card.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                      StarsRow(rating: p.card.rating),
                      Text(tr.t('review.count', {'n': p.card.ratingCount}), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        for (final r in [5, 4, 3, 2, 1])
                          Row(
                            children: [
                              SizedBox(width: 14, child: Text('$r', style: const TextStyle(fontSize: 12))),
                              const Icon(Icons.star_rounded, size: 12, color: AppColors.accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: total == 0 ? 0 : (p.ratingBreakdown[r] ?? 0) / total,
                                    minHeight: 6,
                                    backgroundColor: AppColors.surfaceTint,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_reviews.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr.t('review.empty'), style: const TextStyle(color: AppColors.textMuted)))
        else
          for (final r in _reviews)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // صف كما كان (التاريخ في الطرف)؛ مع الخط المكبّر لا يتجاوز التاريخ 35% من الصف ويلتف
                      LayoutBuilder(
                        builder: (_, box) => Row(
                          children: [
                            StarsRow(rating: r.rating.toDouble()),
                            const SizedBox(width: 8),
                            Expanded(child: Text(r.name ?? tr.t('review.anonymous'), style: const TextStyle(fontWeight: FontWeight.w600))),
                            if (r.at != null)
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.35),
                                child: Text(r.at!, key: const Key('review-date'), textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                              ),
                          ],
                        ),
                      ),
                      if (r.body != null) ...[const SizedBox(height: 6), Text(r.body!, style: const TextStyle(height: 1.5))],
                    ],
                  ),
                ),
              ),
            ),
        if (canMore)
          Center(
            child: TextButton(
              onPressed: _loading ? null : _more,
              child: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(tr.t('review.more')),
            ),
          ),
      ],
    );
  }
}

class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.productId});
  final int productId;
  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  // استثناء موثّق من القاعدة 8 (النص الافتراضي الحقيقي): التقييم رأي العميل نفسه، فلا نجوم مختارة مسبقاً
  // ولا نص جاهز — يختار العميل النجوم بنفسه، والنص فارغ مع تلميح باهت.
  int _rating = 0;
  final _body = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final msg = await ref.read(storeApiProvider).submitReview(widget.productId, _rating, _body.text);
      if (mounted) Navigator.pop(context, msg ?? ref.read(trProvider).t('review.sent'));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(ref.read(trProvider), e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.t('review.write'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: Key('star-$i'),
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.accent, size: 34),
                ),
            ],
          ),
          if (_rating == 0)
            Text(tr.t('review.pick_stars'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
          TextField(
            controller: _body,
            maxLines: 4,
            maxLength: 1000,
            decoration: InputDecoration(hintText: tr.t('review.body_hint')),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: kSaleRed))),
          FilledButton(
            key: const Key('review-send'),
            onPressed: _sending || _rating == 0 ? null : _send,
            child: Text(_sending ? tr.t('common.sending') : tr.t('review.send')),
          ),
        ],
      ),
    );
  }
}
