// بطاقة المنتج (شبكة وقائمة) + زر المفضلة.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import 'common.dart';

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.productId, this.size = 20, this.filledBackground = true});
  final int productId;
  final double size;
  final bool filledBackground;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final fav = ref.watch(sessionProvider.select((s) => s.favorites.contains(productId)));
    final icon = Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: size, color: fav ? kSaleRed : const Color(0xFF4A4F63));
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
  const _Badge(this.text, this.color, {this.fg = Colors.white});
  final String text;
  final Color color;
  final Color fg;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text, textDirection: text.startsWith('-') ? TextDirection.ltr : null, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

List<Widget> _badges(BuildContext context, WidgetRef ref, ProductCard p) {
  final tr = ref.watch(trProvider);
  final cs = Theme.of(context).colorScheme;
  return [
    if (p.discountPercent > 0) _Badge('-${p.discountPercent}%', kSaleRed),
    if (p.isNew) _Badge(tr.t('badge.new'), cs.primary),
    if (p.isBestSeller) _Badge(tr.t('badge.best'), cs.secondary, fg: const Color(0xFF1B1B1B)),
  ];
}

class ProductGridCard extends ConsumerWidget {
  const ProductGridCard({super.key, required this.product});
  final ProductCard product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final p = product;
    return Card(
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
                  PositionedDirectional(
                    top: 6,
                    start: 6,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: _badges(context, ref, p)),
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
                    Text(tr.pick(p.brand!.name, p.brand!.nameEn), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF8A8FA3))),
                  Text(
                    tr.pick(p.name, p.nameEn),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.35),
                  ),
                  const SizedBox(height: 4),
                  PriceTag(price: p.price, compare: p.comparePrice, size: 14.5),
                  if (p.ratingCount > 0) ...[const SizedBox(height: 2), StarsRow(rating: p.rating, count: p.ratingCount, size: 13)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductListTile extends ConsumerWidget {
  const ProductListTile({super.key, required this.product});
  final ProductCard product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final p = product;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/product/${p.id}'),
        child: SizedBox(
          height: 128,
          child: Row(
            children: [
              AspectRatio(aspectRatio: 1, child: NetImage(p.image)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(spacing: 4, runSpacing: 4, children: _badges(context, ref, p)),
                      const SizedBox(height: 4),
                      Text(tr.pick(p.name, p.nameEn), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      PriceTag(price: p.price, compare: p.comparePrice),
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
  }
}

/// صف أفقي من البطاقات (الرئيسية)
class ProductStrip extends StatelessWidget {
  const ProductStrip({super.key, required this.products});
  final List<ProductCard> products;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 268,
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
