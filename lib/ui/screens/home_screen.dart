// الرئيسية: البانرات وصفوف المنتجات كما رتّبها صاحب المتجر في اللوحة (store/home)،
// وأقسام وماركات مختصرة. لا شيء ثابت: صف فارغ لا يُرسله الخادم أصلاً.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

String bannerRoute(StoreBanner b) {
  switch (b.linkType) {
    case 'category':
      return b.linkId == null ? '' : '/products?category=${b.linkId}';
    case 'brand':
      return b.linkId == null ? '' : '/products?brand=${b.linkId}';
    case 'product':
      return b.linkId == null ? '' : '/product/${b.linkId}';
    default:
      return '';
  }
}

String rowRoute(HomeRow r) {
  switch (r.type) {
    case 'category':
      return r.refId == null ? '/products' : '/products?category=${r.refId}';
    case 'brand':
      return r.refId == null ? '/products' : '/products?brand=${r.refId}';
    case 'best':
      return '/products?sort=best';
    case 'new':
      // صف «وصل حديثاً» يرتّب الجديد أولاً ثم الأحدث (لا يقتصر على is_new) ⇒ «الأحدث» بلا فلتر
      return '/products?sort=newest';
    default:
      return '';
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final home = ref.watch(homeProvider);
    final cats = ref.watch(categoriesProvider);
    final brands = ref.watch(brandsProvider);
    final wholesale = ref.watch(configProvider.select((c) => c.value?.wholesaleOnly ?? false));

    // بطاقات الرئيسية تحمل min_qty/qty_step للمنتج ⇒ تحديث قاعدة الأسطر المحفوظة في السلة
    ref.listen<AsyncValue<HomeData>>(homeProvider, (_, next) {
      final h = next.value;
      if (h == null) return;
      notifyQtyAdjusted(context, tr, ref.read(cartProvider.notifier).applyCardRules([for (final r in h.rows) ...r.products]));
    });

    Future<void> refresh() async {
      ref.invalidate(homeProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(brandsProvider);
      ref.invalidate(configProvider);
      await ref.read(homeProvider.future).catchError((_) => const HomeData(banners: [], rows: []));
    }

    return Scaffold(
      floatingActionButton: const WhatsAppFab(heroTag: 'wa-home'),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: StoreHeader()),
            if (wholesale)
              const SliverToBoxAdapter(child: MaxWidth(child: Padding(padding: EdgeInsets.fromLTRB(12, 10, 12, 0), child: WholesaleNotice()))),
            ...home.when(
              loading: () => [const SliverFillRemaining(hasScrollBody: false, child: LoadingView())],
              error: (e, _) => [SliverFillRemaining(hasScrollBody: false, child: ErrorView(error: e, onRetry: refresh))],
              data: (h) {
                final catList = cats.value ?? const <StoreCategory>[];
                final brandList = brands.value ?? const <BrandRef>[];
                if (h.isEmpty && catList.isEmpty) {
                  return [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: MessageView(brand: true, icon: Icons.storefront_outlined, title: tr.t('home.empty'), subtitle: tr.t('home.empty_hint')),
                    ),
                  ];
                }
                return [
                  if (h.banners.isNotEmpty) SliverToBoxAdapter(child: MaxWidth(child: BannerCarousel(banners: h.banners))),
                  if (catList.isNotEmpty) ...[
                    SliverToBoxAdapter(child: MaxWidth(child: SectionTitle(tr.t('home.categories'), action: tr.t('common.see_all'), onAction: () => context.go('/categories')))),
                    SliverToBoxAdapter(child: MaxWidth(child: _CategoryStrip(categories: catList))),
                  ],
                  for (final r in h.rows) ...[
                    SliverToBoxAdapter(
                      child: MaxWidth(
                        child: SectionTitle(
                          tr.pick(r.title, r.titleEn),
                          action: rowRoute(r).isEmpty ? null : tr.t('common.see_all'),
                          onAction: rowRoute(r).isEmpty ? null : () => context.push(rowRoute(r)),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(child: MaxWidth(child: ProductStrip(products: r.products))),
                  ],
                  if (brandList.isNotEmpty) ...[
                    SliverToBoxAdapter(child: MaxWidth(child: SectionTitle(tr.t('home.brands')))),
                    SliverToBoxAdapter(child: MaxWidth(child: _BrandStrip(brands: brandList))),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 90)),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class BannerCarousel extends ConsumerStatefulWidget {
  const BannerCarousel({super.key, required this.banners});
  final List<StoreBanner> banners;
  @override
  ConsumerState<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends ConsumerState<BannerCarousel> {
  final _pc = PageController(viewportFraction: 0.92);
  int _index = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          AspectRatio(
            // الهاتف 2.2، والشاشات العريضة (تابلت) أعرض كي لا يملأ البانر الشاشة
            aspectRatio: MediaQuery.sizeOf(context).width >= 700 ? 3.4 : 2.2,
            child: PageView.builder(
              controller: _pc,
              itemCount: widget.banners.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final b = widget.banners[i];
                final route = bannerRoute(b);
                final title = b.title == null ? null : tr.pick(b.title!, b.titleEn);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Material(
                      child: InkWell(
                        onTap: route.isEmpty ? null : () => context.push(route),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            NetImage(b.image),
                            if (title != null && title.isNotEmpty)
                              PositionedDirectional(
                                start: 0,
                                end: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(14, 24, 14, 10),
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black54]),
                                  ),
                                  child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.banners.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.banners.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _index ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(color: i == _index ? cs.primary : kBorderStrong, borderRadius: BorderRadius.circular(4)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip({required this.categories});
  final List<StoreCategory> categories;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      // 104 بالخط العادي، ويطول سطر الاسم مع تكبير خط الجوال كي لا يتجاوز
      height: 104 + (textScaleFactorOf(context) > 1 ? (textScaleFactorOf(context) - 1) * 26 : 0),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final c = categories[i];
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.push('/products?category=${c.id}'),
            child: SizedBox(
              width: 76,
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface, border: Border.all(color: cs.primary.withValues(alpha: 0.15))),
                    clipBehavior: Clip.antiAlias,
                    child: NetImage(c.image, icon: Icons.category_outlined),
                  ),
                  const SizedBox(height: 6),
                  Text(tr.pick(c.name, c.nameEn), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BrandStrip extends ConsumerWidget {
  const _BrandStrip({required this.brands});
  final List<BrandRef> brands;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: brands.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final b = brands[i];
          return SizedBox(
            width: 112,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/products?brand=${b.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: b.logo != null
                      ? NetImage(b.logo, fit: BoxFit.contain, icon: Icons.sell_outlined)
                      : Center(child: Text(tr.pick(b.name, b.nameEn), textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700))),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
