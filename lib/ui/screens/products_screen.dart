// قائمة المنتجات: بحث + فرز (الأحدث/السعر/الأكثر مبيعاً/التقييم) + فلترة (السعر، الماركة، الجديد، المتوفر)
// + عرض شبكي أو قائمة + تحميل الصفحات تباعاً. كل الفلترة والفرز على الخادم (store/products).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/store_api.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key, required this.initial});
  final ProductQuery initial;

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  late ProductQuery _q = widget.initial;
  late final TextEditingController _search = TextEditingController(text: widget.initial.q ?? '');
  final _scroll = ScrollController();
  final List<ProductCard> _items = [];
  PageMeta _meta = const PageMeta();
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  bool _grid = true;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(storeApiProvider).products(_q);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.products);
        _meta = page.meta;
        _loading = false;
      });
      _syncCartRules(page.products);
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// بطاقات store/products تحمل min_qty/qty_step للمنتج ⇒ تحديث قواعد الأسطر المحفوظة في السلة
  void _syncCartRules(List<ProductCard> cards) =>
      notifyQtyAdjusted(context, ref.read(trProvider), ref.read(cartProvider.notifier).applyCardRules(cards));

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_meta.hasMore || _error != null) return;
    final seq = _seq;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(storeApiProvider).products(_q, page: _meta.page + 1);
      if (!mounted || seq != _seq) return;
      setState(() {
        final ids = _items.map((p) => p.id).toSet();
        _items.addAll(page.products.where((p) => !ids.contains(p.id)));
        _meta = page.meta;
      });
      _syncCartRules(page.products);
    } catch (e) {
      if (mounted) showSnack(context, errorText(ref.read(trProvider), e), error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _apply(ProductQuery q) {
    if (q == _q) return;
    _q = q;
    _load();
  }

  String _title(Tr tr) {
    if (_q.category != null) {
      final cats = ref.read(categoriesProvider).value ?? const [];
      final c = _findCat(cats, _q.category!);
      if (c != null) return tr.pick(c.name, c.nameEn);
    }
    if (_q.brand != null) {
      final b = (ref.read(brandsProvider).value ?? const []).where((b) => b.id == _q.brand).firstOrNull;
      if (b != null) return tr.pick(b.name, b.nameEn);
    }
    return tr.t('products.title');
  }

  static StoreCategory? _findCat(List<StoreCategory> list, int id) {
    for (final c in list) {
      if (c.id == id) return c;
      final s = _findCat(c.children, id);
      if (s != null) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    ref.watch(categoriesProvider);
    ref.watch(brandsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_title(tr))),
      body: Column(
        children: [
          Container(
            color: Theme.of(context).colorScheme.primary,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              key: const Key('products-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              maxLength: 100,
              onChanged: (_) => setState(() {}), // يظهر زر المسح أثناء الكتابة
              onSubmitted: (v) => _apply(_q.copyWith(q: v.trim())),
              decoration: InputDecoration(
                counterText: '',
                hintText: tr.t('search.hint'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        tooltip: tr.t('common.clear'),
                        onPressed: () {
                          _search.clear();
                          _apply(_q.copyWith(q: ''));
                        },
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
              ),
            ),
          ),
          _Toolbar(
            total: _loading ? null : _meta.total,
            sort: _q.sort,
            filters: _q.activeFilters,
            grid: _grid,
            onSort: () async {
              final s = await showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (_) => _SortSheet(current: _q.sort));
              if (s != null) _apply(_q.copyWith(sort: s));
            },
            onFilter: () async {
              final q = await showModalBottomSheet<ProductQuery>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _FilterSheet(query: _q),
              );
              if (q != null) _apply(q);
            },
            onToggleView: () => setState(() => _grid = !_grid),
          ),
          Expanded(child: _body(tr)),
        ],
      ),
    );
  }

  Widget _body(Tr tr) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(error: _error!, onRetry: _load);
    if (_items.isEmpty) {
      return MessageView(
        brand: true,
        icon: Icons.search_off_rounded,
        title: tr.t('products.empty'),
        subtitle: tr.t('products.empty_hint'),
        actionLabel: (_q.activeFilters > 0 || (_q.q ?? '').isNotEmpty) ? tr.t('products.clear_filters') : null,
        onAction: () {
          _search.clear();
          _apply(ProductQuery(category: _q.category, sort: _q.sort));
        },
      );
    }
    final footer = _loadingMore ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())) : const SizedBox(height: 24);
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(builder: (context, box) {
        if (_grid) {
          final cols = gridColumns(box.maxWidth);
          return CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid(
                  gridDelegate: productGridDelegate(context, width: box.maxWidth - 24, cols: cols),
                  delegate: SliverChildBuilderDelegate((_, i) => ProductGridCard(product: _items[i]), childCount: _items.length),
                ),
              ),
              SliverToBoxAdapter(child: footer),
            ],
          );
        }
        final cols = (box.maxWidth / 420).floor().clamp(1, 3);
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: productListTileExtent(context)),
                delegate: SliverChildBuilderDelegate((_, i) => ProductListTile(product: _items[i]), childCount: _items.length),
              ),
            ),
            SliverToBoxAdapter(child: footer),
          ],
        );
      }),
    );
  }
}

class _Toolbar extends ConsumerWidget {
  const _Toolbar({
    required this.total,
    required this.sort,
    required this.filters,
    required this.grid,
    required this.onSort,
    required this.onFilter,
    required this.onToggleView,
  });
  final int? total;
  final String sort;
  final int filters;
  final bool grid;
  final VoidCallback onSort;
  final VoidCallback onFilter;
  final VoidCallback onToggleView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final sortBtn = TextButton.icon(key: const Key('sort-btn'), onPressed: onSort, icon: const Icon(Icons.sort_rounded, size: 20), label: Text(tr.t('sort.$sort')));
    final filterBtn = TextButton.icon(
      key: const Key('filter-btn'),
      onPressed: onFilter,
      icon: Badge(isLabelVisible: filters > 0, label: Text('$filters'), child: const Icon(Icons.tune_rounded, size: 20)),
      label: Text(tr.t('filter.title')),
    );
    final toggle = IconButton(
      key: const Key('view-toggle'),
      tooltip: grid ? tr.t('products.view_list') : tr.t('products.view_grid'),
      onPressed: onToggleView,
      icon: Icon(grid ? Icons.view_list_rounded : Icons.grid_view_rounded),
    );
    final count = total == null ? null : Text(tr.t('products.count', {'n': total}), overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5));
    return Material(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        // بالخط العادي الصف نفسه كما كان؛ مع الخط المكبّر تلتف العناصر لسطر ثانٍ بدل أن تتجاوز
        child: isLargeText(context)
            ? Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [sortBtn, filterBtn, ?count, toggle],
              )
            : Row(
                children: [
                  sortBtn,
                  filterBtn,
                  const Spacer(),
                  if (count != null) Flexible(child: count),
                  toggle,
                ],
              ),
      ),
    );
  }
}

class _SortSheet extends ConsumerWidget {
  const _SortSheet({required this.current});
  final String current;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    return SafeArea(
      child: RadioGroup<String>(
        groupValue: current,
        onChanged: (v) => Navigator.pop(context, v),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr.t('sort.title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            for (final s in kSorts) RadioListTile<String>(value: s, title: Text(tr.t('sort.$s'))),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.query});
  final ProductQuery query;
  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late final _min = TextEditingController(text: _fmt(widget.query.minPrice));
  late final _max = TextEditingController(text: _fmt(widget.query.maxPrice));
  late bool _new = widget.query.onlyNew;
  late bool _stock = widget.query.inStock;
  late int? _brand = widget.query.brand;

  static String _fmt(double? v) => v == null ? '' : (v == v.roundToDouble() ? '${v.toInt()}' : '$v');
  static double? _num(String s) {
    final t = s.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}').replaceAll('٫', '.');
    return t.isEmpty ? null : double.tryParse(t);
  }

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final brands = ref.watch(brandsProvider).value ?? const <BrandRef>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr.t('filter.title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text(tr.t('filter.price'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: tr.t('filter.min')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: tr.t('filter.max')),
                    ),
                  ),
                ],
              ),
              SwitchListTile(contentPadding: EdgeInsets.zero, value: _new, onChanged: (v) => setState(() => _new = v), title: Text(tr.t('filter.only_new'))),
              SwitchListTile(contentPadding: EdgeInsets.zero, value: _stock, onChanged: (v) => setState(() => _stock = v), title: Text(tr.t('filter.in_stock'))),
              if (brands.isNotEmpty) ...[
                Text(tr.t('filter.brand'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(label: Text(tr.t('filter.all_brands')), selected: _brand == null, onSelected: (_) => setState(() => _brand = null)),
                    for (final b in brands)
                      ChoiceChip(label: Text(tr.pick(b.name, b.nameEn)), selected: _brand == b.id, onSelected: (_) => setState(() => _brand = b.id)),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, ProductQuery(q: widget.query.q, category: widget.query.category, sort: widget.query.sort)),
                      child: Text(tr.t('filter.reset')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () {
                        final min = _num(_min.text);
                        final max = _num(_max.text);
                        Navigator.pop(
                          context,
                          ProductQuery(
                            q: widget.query.q,
                            category: widget.query.category,
                            sort: widget.query.sort,
                            brand: _brand,
                            minPrice: min,
                            maxPrice: max,
                            onlyNew: _new,
                            inStock: _stock,
                          ),
                        );
                      },
                      child: Text(tr.t('filter.apply')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
