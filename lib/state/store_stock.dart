import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/store_api.dart';
import 'providers.dart';

final stockPollerProvider = Provider.autoDispose<StockPoller>((ref) {
  final poller = StockPoller(ref.watch(storeApiProvider));
  ref.onDispose(poller.dispose);
  return poller;
});

typedef StockListener = void Function(ProductCard?);

/// مؤقت واحد لكل بطاقات المتجر مع تجميع المعرّفات وإسقاط الردود القديمة.
class StockPoller with WidgetsBindingObserver {
  StockPoller(this.api) {
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) _start();
  }

  final StoreApi api;
  final _listeners = <StockListener, int>{};
  Timer? _timer;
  int _generation = 0;
  bool _running = false;

  void attach(StockListener listener, int id) => _listeners[listener] = id;
  void detach(StockListener listener) => _listeners.remove(listener);

  void _start() {
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
      unawaited(refresh());
    } else {
      _generation++;
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> refresh() async {
    if (_running || _timer == null || _listeners.isEmpty) return;
    _running = true;
    final epoch = _generation;
    final snapshot = Map.of(_listeners);
    final ids = snapshot.values.toSet().toList();
    try {
      for (var i = 0; i < ids.length; i += 50) {
        final batch = ids.skip(i).take(50).toList();
        Map<int, ProductCard> values;
        try {
          values = await api.stock(batch);
        } catch (_) {
          // لا تعرض رصيداً قديماً على أنه مؤكد عند فقد الاتصال.
          values = {};
        }
        if (epoch != _generation) return;
        for (final entry in snapshot.entries) {
          if (batch.contains(entry.value) && _listeners[entry.key] == entry.value) {
            entry.key(values[entry.value]);
          }
        }
      }
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _listeners.clear();
    WidgetsBinding.instance.removeObserver(this);
  }
}
