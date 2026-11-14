// الإطار: الشريط السفلي (الرئيسية، التصنيفات، السلة، المفضلة، الحساب) + الشريط العلوي الكحلي بالبحث والشعار.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_config.dart';
import '../state/providers.dart';
import 'widgets/common.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final count = ref.watch(cartCountProvider);
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: tr.t('nav.home')),
          NavigationDestination(icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view_rounded), label: tr.t('nav.categories')),
          NavigationDestination(
            icon: Badge(isLabelVisible: count > 0, label: Text('$count'), child: const Icon(Icons.shopping_bag_outlined)),
            selectedIcon: Badge(isLabelVisible: count > 0, label: Text('$count'), child: const Icon(Icons.shopping_bag_rounded)),
            label: tr.t('nav.cart'),
          ),
          NavigationDestination(icon: const Icon(Icons.favorite_border_rounded), selectedIcon: const Icon(Icons.favorite_rounded), label: tr.t('nav.favorites')),
          NavigationDestination(icon: const Icon(Icons.person_outline_rounded), selectedIcon: const Icon(Icons.person_rounded), label: tr.t('nav.account')),
        ],
      ),
    );
  }
}

/// زر تبديل اللغة «ع | EN»
class LangToggle extends ConsumerWidget {
  const LangToggle({super.key, this.light = true});
  final bool light;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(langProvider);
    final fg = light ? Colors.white : Theme.of(context).colorScheme.primary;
    return TextButton(
      key: const Key('lang-toggle'),
      style: TextButton.styleFrom(
        foregroundColor: fg,
        minimumSize: const Size(48, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: fg.withValues(alpha: 0.5))),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: () => ref.read(langProvider.notifier).toggle(),
      child: Text(code == 'ar' ? 'English' : 'عربي', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}

/// الشريط العلوي: الشعار والاسم + تبديل اللغة، وتحته حقل البحث
class StoreHeader extends ConsumerWidget {
  const StoreHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cs = Theme.of(context).colorScheme;
    return Container(
      color: cs.primary,
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 10, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              const BrandLogo(size: 28, onDark: true),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr.pick(AppConfig.companyName, AppConfig.companyNameEn),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              const LangToggle(),
            ],
          ),
          const SizedBox(height: 12),
          SearchField(onSubmitted: (q) => context.push(Uri(path: '/products', queryParameters: {'q': q}).toString())),
        ],
      ),
    );
  }
}

class SearchField extends ConsumerStatefulWidget {
  const SearchField({super.key, required this.onSubmitted, this.initial = ''});
  final ValueChanged<String> onSubmitted;
  final String initial;
  @override
  ConsumerState<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<SearchField> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final q = _c.text.trim();
    if (q.isNotEmpty) widget.onSubmitted(q);
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    return TextField(
      key: const Key('search-field'),
      controller: _c,
      textInputAction: TextInputAction.search,
      maxLength: 100,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        counterText: '',
        hintText: tr.t('search.hint'),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _c.text.isEmpty
            ? IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _submit, tooltip: tr.t('search.go'))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  key: const Key('search-clear'),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: tr.t('common.clear'),
                  onPressed: () => setState(_c.clear),
                ),
                IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _submit, tooltip: tr.t('search.go')),
              ]),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
      ),
    );
  }
}
