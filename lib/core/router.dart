// المسارات (go_router): خمسة تبويبات في الشريط السفلي + شاشات فوقها.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../data/store_api.dart';
import '../ui/screens/account_screens.dart';
import '../ui/screens/cart_screen.dart';
import '../ui/screens/categories_screen.dart';
import '../ui/screens/checkout_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/orders_screens.dart';
import '../ui/screens/product_screen.dart';
import '../ui/screens/products_screen.dart';
import '../ui/shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

ProductQuery queryFromUri(Uri u) {
  final p = u.queryParameters;
  double? d(String k) => p[k] == null ? null : double.tryParse(p[k]!);
  return ProductQuery(
    q: p['q'],
    category: int.tryParse(p['category'] ?? ''),
    brand: int.tryParse(p['brand'] ?? ''),
    minPrice: d('min_price'),
    maxPrice: d('max_price'),
    onlyNew: p['new'] == '1',
    inStock: p['in_stock'] == '1',
    sort: kSorts.contains(p['sort']) ? p['sort']! : 'newest',
  );
}

GoRouter buildRouter({String initialLocation = '/home'}) => GoRouter(
      navigatorKey: _rootKey,
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/cart', builder: (_, _) => const CartScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/account', builder: (_, _) => const AccountScreen())]),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: '/products',
          builder: (_, s) => ProductsScreen(key: ValueKey(s.uri.toString()), initial: queryFromUri(s.uri)),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: '/product/:id',
          builder: (_, s) => ProductScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
        ),
        GoRoute(parentNavigatorKey: _rootKey, path: '/checkout', builder: (_, _) => const CheckoutScreen()),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: '/order-done',
          builder: (_, s) => OrderDoneScreen(args: s.extra is OrderDoneArgs ? s.extra as OrderDoneArgs : null),
        ),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: '/track',
          builder: (_, s) => TrackScreen(
            number: int.tryParse(s.uri.queryParameters['number'] ?? ''),
            token: s.extra is String ? s.extra as String : null, // الرمز لا يوضع في الرابط
          ),
        ),
        GoRoute(parentNavigatorKey: _rootKey, path: '/orders', builder: (_, _) => const OrdersScreen()),
        GoRoute(
          parentNavigatorKey: _rootKey,
          path: '/order',
          builder: (_, s) => OrderDetailScreen(order: s.extra is StoreOrder ? s.extra as StoreOrder : null),
        ),
        GoRoute(parentNavigatorKey: _rootKey, path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(parentNavigatorKey: _rootKey, path: '/addresses', builder: (_, _) => const AddressesScreen()),
        GoRoute(parentNavigatorKey: _rootKey, path: '/settings', builder: (_, _) => const SettingsScreen()),
      ],
    );
