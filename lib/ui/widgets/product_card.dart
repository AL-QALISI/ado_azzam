// بطاقة المنتج (شبكة وقائمة) + زر المفضلة.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../state/store_stock.dart';
import 'common.dart';
import 'ribbon_badge.dart';

/// رصيد المنتج ككل، مستقل عن حد طلب اللون أو المقاس.
class StockQuantity extends ConsumerStatefulWidget {
  const StockQuantity(this.product, {super.key});
  final ProductCard product;

  @override
  ConsumerState<StockQuantity> createState() => _StockQuantityState();
}

class _StockQuantityState extends ConsumerState<StockQuantity> {
  StockPoller? _poller;
  StockListener? _listener;
  ProductCard? _latest;
  bool _updated = false;

  void _detach() {
    if (_listener != null) _poller?.detach(_listener!);
    _listener = null;
    _updated = false;
  }

  @override
  void didUpdateWidget(StockQuantity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.product, widget.product)) _detach();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final poller = ref.watch(stockPollerProvider);
    if (_listener == null || _poller != poller) {
      _detach();
      _poller = poller;
      _listener = (value) {
        if (!mounted) return;
        setState(() {
          _latest = value;
          _updated = true;
        });
      };
      poller.attach(_listener!, widget.product.id);
    }
    final product = _updated ? _latest : widget.product;
    final n = product?.balance;
    if (n == null) return const SizedBox.shrink();
    final tr = ref.watch(trProvider);
    final qty = n.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    final unit = product?.stockUnit?.trim() ?? '';
    final label = tr.pick('المخزون', 'In stock');
    final value = '$label: $qty${unit.isEmpty ? '' : ' $unit'}';
    return Tooltip(
      message: value,
      child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
    );
  }
}

/// ارتفاع منطقة النص في بطاقة الشبكة بالخط العادي (الماركة + الاسم بسطرين + السعر + النجوم).
/// مع تكبير خط الجوال تطول البطاقة بقدر زيادة هذه المنطقة، فتبقى الصورة بمقاسها ولا يتجاوز النص.
const double kGridCardTextBase = 112;

/// سطر الرصيد مع الزيادة المطلوبة عند تكبير الخط
/// (f − 1) × الأساس، حيث f نسبة التكبير على نص 14 — لا scale(112) لأن التكبير غير خطي في أندرويد 14
double productCardTextExtra(BuildContext context) {
  final f = textScaleFactorOf(context);
  return 16 * f + (f > 1 ? (f - 1) * kGridCardTextBase : 0);
}

/// شبكة بطاقات المنتجات: نسبة 0.62 بالخط العادي كما كانت، وتطول البطاقة مع تكبير الخط.
/// [width] عرض الشبكة بعد الهوامش.
SliverGridDelegate productGridDelegate(BuildContext context, {required double width, required int cols, double spacing = 10}) {
  final tile = (width - spacing * (cols - 1)) / cols;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: cols,
    mainAxisSpacing: spacing,
    crossAxisSpacing: spacing,
    mainAxisExtent: tile / 0.62 + productCardTextExtra(context),
  );
}

/// زيادة ارتفاع بطاقة القائمة لكل ضعف في الخط (الاسم بسطرين + السعر الذي قد يلتف لسطرين)
const double kListTileTextBase = 216;

/// ارتفاع بطاقة القائمة: 144 بالخط العادي، ويطول مع تكبير الخط (الصورة تبقى بعرض 128)
double productListTileExtent(BuildContext context) {
  final f = textScaleFactorOf(context);
  return 144 + (f > 1 ? (f - 1) * kListTileTextBase : 0);
}

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.productId, this.size = 20, this.filledBackground = true});
  final int productId;
  final double size;
  final bool filledBackground;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final fav = ref.watch(sessionProvider.select((s) => s.favorites.contains(productId)));
    final icon = Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: size, color: fav ? kSaleRed : AppColors.textPrimary);
    return Material(
      color: filledBackground ? Colors.white.withValues(alpha: 0.92) : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          if (!ref.read(sessionProvider).loggedIn) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(tr.t('fav.login_required')),
                action: SnackBarAction(label: tr.t('account.login'), onPressed: () => context.push('/login')),
              ));
            return;
          }
          try {
            await ref.read(sessionProvider.notifier).toggleFavorite(productId);
          } catch (e) {
            if (context.mounted) showSnack(context, errorText(tr, e), error: true);
          }
        },
        child: Padding(padding: const EdgeInsets.all(7), child: icon),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.look);
  final String text;
  final BadgeLook look; // الخلفية والنص من store/config.badges
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(6)),
        // شارة صغيرة فوق الصورة: تكبيرها محدود محلياً بـ ×1.3 (مثل شريط «جديد») كي لا تغطي الصورة
        child: Text(
          text,
          maxLines: 1,
          textDirection: text.startsWith('-') ? TextDirection.ltr : null,
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
          style: TextStyle(color: look.fg, fontSize: 11, fontWeight: FontWeight.w800),
        ),
      );
}

/// شارات بطاقة واحدة: شريط واحد على الأكثر (أول شارة شكلها ribbon بالترتيب جديد ← خصم ← الأكثر مبيعاً)
/// والباقي شارات صغيرة.
class _CardBadges {
  final RibbonBadge? ribbon;
  final List<Widget> pills;
  const _CardBadges(this.ribbon, this.pills);
}

_CardBadges _badges(WidgetRef ref, ProductCard p) {
  final tr = ref.watch(trProvider);
  final b = ref.watch(badgesProvider);
  final isNew = (tr.t('badge.new'), b.newBadge);
  final discount = ('-${p.discountPercent}%', b.discount);
  final best = (tr.t('badge.best'), b.best);
  // ترتيب أولوية الشريط، ثم ترتيب الشارات الصغيرة كما كان (خصم، جديد، الأكثر مبيعاً)
  final byPriority = [if (p.isNew) isNew, if (p.discountPercent > 0) discount, if (p.isBestSeller) best];
  final pillOrder = [if (p.discountPercent > 0) discount, if (p.isNew) isNew, if (p.isBestSeller) best];
  final chosen = byPriority.where((x) => x.$2.style == BadgeShape.ribbon).firstOrNull;
  final ribbon = chosen == null ? null : RibbonBadge(text: chosen.$1, background: chosen.$2.bg, foreground: chosen.$2.fg);
  final pills = [for (final x in pillOrder) if (x != chosen) _Badge(x.$1, x.$2)];
  return _CardBadges(ribbon, pills);
}

class ProductGridCard extends ConsumerWidget {
  const ProductGridCard({super.key, required this.product});
  final ProductCard product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final p = product;
    final badges = _badges(ref, p);
    final ribbon = badges.ribbon;
    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/product/${p.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(p.image),
                  // مع الشريط في الزاوية العلوية تنتقل الشارات الصغيرة إلى أسفل الصورة حتى لا تتداخل معه
                  if (badges.pills.isNotEmpty)
                    PositionedDirectional(
                      top: ribbon == null ? 6 : null,
                      bottom: ribbon == null ? null : (p.inStock ? 6 : 28),
                      start: 6,
                      child: Column(
                        key: const Key('pill-badges'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: badges.pills,
                      ),
                    ),
                  PositionedDirectional(top: 4, end: 4, child: FavoriteButton(productId: p.id, size: 18)),
                  if (!p.inStock)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        color: Colors.black54,
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(tr.t('product.out_of_stock'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p.brand != null)
                    Text(tr.pick(p.brand!.name, p.brand!.nameEn), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  Text(
                    tr.pick(p.name, p.nameEn),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35),
                  ),
                  const SizedBox(height: 4),
                  PriceTag(price: p.price, compare: p.comparePrice, size: 14.5),
                  StockQuantity(p),
                  if (p.ratingCount > 0) ...[const SizedBox(height: 2), StarsRow(rating: p.rating, count: p.ratingCount, size: 13)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (ribbon == null) return card;
    return Stack(children: [card, ribbon]);
  }
}

class ProductListTile extends ConsumerWidget {
  const ProductListTile({super.key, required this.product});
  final ProductCard product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final p = product;
    final badges = _badges(ref, p);
    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/product/${p.id}'),
        child: SizedBox(
          height: productListTileExtent(context),
          child: Row(
            children: [
              // عرض ثابت 128 (مربعة بالخط العادي كما كانت)؛ مع الخط المكبّر تطول البطاقة ولا تتسع الصورة على حساب النص
              SizedBox(width: 128, child: NetImage(p.image)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(spacing: 4, runSpacing: 4, children: badges.pills),
                      const SizedBox(height: 4),
                      Text(tr.pick(p.name, p.nameEn), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      PriceTag(price: p.price, compare: p.comparePrice),
                      StockQuantity(p),
                      if (!p.inStock) Text(tr.t('product.out_of_stock'), style: const TextStyle(color: kSaleRed, fontSize: 12)),
                    ],
                  ),
                ),
              ),
              Padding(padding: const EdgeInsets.all(6), child: Align(alignment: Alignment.topCenter, child: FavoriteButton(productId: p.id, filledBackground: false))),
            ],
          ),
        ),
      ),
    );
    // الشريط فوق زاوية الصورة (أول الصف ⇒ جهة البداية)، والشارات الصغيرة تبقى بجانب الاسم
    if (badges.ribbon == null) return card;
    return Stack(children: [card, badges.ribbon!]);
  }
}

/// صف أفقي من البطاقات (الرئيسية)
class ProductStrip extends StatelessWidget {
  const ProductStrip({super.key, required this.products});
  final List<ProductCard> products;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 268 + productCardTextExtra(context),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 162, child: ProductGridCard(product: products[i])),
      ),
    );
  }
}
