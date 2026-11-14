// التصنيفات: تبويبان «الأقسام» (شجرة من store/categories) و«الماركات» (store/brands).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../state/providers.dart';
import '../shell.dart';
import '../widgets/common.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr.t('nav.categories')),
          actions: [
            IconButton(icon: const Icon(Icons.search_rounded), tooltip: tr.t('search.go'), onPressed: () => context.push('/products')),
            const Padding(padding: EdgeInsetsDirectional.only(end: 8), child: LangToggle()),
          ],
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Theme.of(context).colorScheme.secondary,
            labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
            tabs: [Tab(text: tr.t('cat.tab_categories')), Tab(text: tr.t('cat.tab_brands'))],
          ),
        ),
        body: const TabBarView(children: [_CategoriesTab(), _BrandsTab()]),
      ),
    );
  }
}

class _CategoriesTab extends ConsumerWidget {
  const _CategoriesTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final async = ref.watch(categoriesProvider);
    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
      data: (cats) {
        if (cats.isEmpty) return MessageView(brand: true, icon: Icons.category_outlined, title: tr.t('cat.empty'));
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
            await ref.read(categoriesProvider.future).catchError((_) => <StoreCategory>[]);
          },
          child: MaxWidth(
            max: 900,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.push('/products'),
                  icon: const Icon(Icons.apps_rounded),
                  label: Text(tr.t('cat.all_products')),
                ),
                const SizedBox(height: 10),
                for (final c in cats) Padding(padding: const EdgeInsets.only(bottom: 8), child: _CategoryTile(category: c)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category});
  final StoreCategory category;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final c = category;
    final leading = SizedBox(width: 48, height: 48, child: NetImage(c.image, radius: 10, icon: Icons.category_outlined));
    final title = Text(tr.pick(c.name, c.nameEn), style: const TextStyle(fontWeight: FontWeight.w700));
    if (c.children.isEmpty) {
      return Card(
        child: ListTile(
          leading: leading,
          title: title,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/products?category=${c.id}'),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: leading,
        title: title,
        shape: const Border(),
        children: [
          ListTile(
            dense: true,
            contentPadding: const EdgeInsetsDirectional.only(start: 72, end: 16),
            title: Text(tr.t('cat.all_in', {'name': tr.pick(c.name, c.nameEn)}), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
            onTap: () => context.push('/products?category=${c.id}'),
          ),
          for (final s in c.children)
            Padding(padding: const EdgeInsetsDirectional.only(start: 24, end: 8, bottom: 6), child: _CategoryTile(category: s)),
        ],
      ),
    );
  }
}

class _BrandsTab extends ConsumerWidget {
  const _BrandsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final async = ref.watch(brandsProvider);
    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(brandsProvider)),
      data: (brands) {
        if (brands.isEmpty) return MessageView(brand: true, icon: Icons.sell_outlined, title: tr.t('cat.brands_empty'));
        return LayoutBuilder(
          builder: (context, box) => GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: gridColumns(box.maxWidth, minTile: 120).clamp(3, 6),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.9,
            ),
            itemCount: brands.length,
            itemBuilder: (_, i) {
              final b = brands[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push('/products?brand=${b.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        Expanded(child: NetImage(b.logo, fit: BoxFit.contain, icon: Icons.sell_outlined)),
                        const SizedBox(height: 6),
                        Text(tr.pick(b.name, b.nameEn), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
