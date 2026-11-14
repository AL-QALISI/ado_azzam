// تأكيد الطلب، تتبع الطلب، طلباتي، وتفاصيل الطلب.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart' show OrderDoneArgs;

// ---------------------------------------------------------------------
// تأكيد الطلب ورقمه
// ---------------------------------------------------------------------
class OrderDoneScreen extends ConsumerWidget {
  const OrderDoneScreen({super.key, required this.args});
  final OrderDoneArgs? args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final a = args;
    if (a == null) {
      return Scaffold(
        appBar: AppBar(),
        body: MessageView(icon: Icons.receipt_long_outlined, title: tr.t('orders.title'), actionLabel: tr.t('orders.title'), onAction: () => context.go('/orders')),
      );
    }
    final wa = a.channel == 'whatsapp';
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(tr.t('done.title'))),
      body: MaxWidth(
        max: 560,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: (wa ? kWhatsAppGreen : Theme.of(context).colorScheme.primary).withValues(alpha: 0.1), shape: BoxShape.circle),
                child: Icon(wa ? Icons.chat_rounded : Icons.check_circle_rounded, size: 56, color: wa ? kWhatsAppGreen : const Color(0xFF1E8E3E)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              wa ? tr.t('done.whatsapp_message') : tr.t('done.app_message'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.5),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(tr.t('done.number'), style: const TextStyle(color: Color(0xFF6B7085))),
                    Text('#${a.order.number}', key: const Key('order-number'), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary)),
                    if (a.order.order != null) ...[
                      const Divider(height: 24),
                      Row(children: [
                        Expanded(child: Text(tr.t('summary.total'))),
                        Text(money(a.order.order!.total, ref.watch(currencyProvider)), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (wa && a.order.whatsappUrl != null) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kWhatsAppGreen),
                onPressed: () async {
                  final ok = await openUrl(a.order.whatsappUrl!);
                  if (!ok && context.mounted) showSnack(context, tr.t('wa.cannot_open'), error: true);
                },
                icon: const Icon(Icons.chat_rounded),
                label: Text(a.whatsappOpened ? tr.t('done.open_whatsapp_again') : tr.t('done.open_whatsapp')),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton.icon(
              key: const Key('track-btn'),
              onPressed: () => context.push('/track?number=${a.order.number}', extra: a.order.token),
              icon: const Icon(Icons.local_shipping_outlined),
              label: Text(tr.t('done.track')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => context.go('/home'), child: Text(tr.t('done.continue'))),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// عرض طلب (الحالة + الأصناف + المبالغ) — مشترك بين التتبع وتفاصيل «طلباتي»
// ---------------------------------------------------------------------
class OrderView extends ConsumerWidget {
  const OrderView({super.key, required this.order});
  final StoreOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final cur = ref.watch(currencyProvider);
    final o = order;
    final cs = Theme.of(context).colorScheme;
    final step = StoreOrder.flow.indexOf(o.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(tr.t('orders.number', {'n': o.number}), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                  StatusChip(status: o.status, label: o.statusLabel),
                ]),
                if (o.at != null) Text(o.at!, style: const TextStyle(color: Color(0xFF6B7085))),
                const SizedBox(height: 12),
                if (o.cancelled)
                  Text(tr.t('orders.cancelled_note'), style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600))
                else
                  for (var i = 0; i < StoreOrder.flow.length; i++)
                    Row(
                      children: [
                        Icon(i <= step ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: i <= step ? cs.primary : const Color(0xFFC3C7D4), size: 22),
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(statusLabel(tr, StoreOrder.flow[i]), style: TextStyle(fontWeight: i == step ? FontWeight.w800 : FontWeight.w500, color: i <= step ? null : const Color(0xFF8A8FA3))),
                        ),
                      ],
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr.t('orders.items'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                for (final it in o.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${tr.pick(it.name, it.nameEn)} × ${it.qty}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              if (it.size != null || it.color != null)
                                Text(
                                  [if (it.size != null) '${tr.t('product.size')}: ${it.size}', if (it.color != null) '${tr.t('product.color')}: ${it.color}'].join(' · '),
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF6B7085)),
                                ),
                            ],
                          ),
                        ),
                        Text(money(it.lineTotal, cur), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                const Divider(height: 18),
                _kv(tr.t('summary.subtotal'), money(o.subtotal, cur)),
                if (o.discount > 0) _kv(o.coupon != null ? tr.t('summary.discount_code', {'code': o.coupon}) : tr.t('summary.discount'), '-${money(o.discount, cur)}'),
                if (o.type == 'delivery') _kv(tr.t('summary.delivery'), o.deliveryFee == 0 ? tr.t('summary.free') : money(o.deliveryFee, cur)),
                _kv(tr.t('summary.total'), money(o.total, cur), bold: true),
                if (o.address != null) ...[const SizedBox(height: 8), Text('${tr.t('checkout.address')}: ${o.address}', style: const TextStyle(color: Color(0xFF4A4F63)))],
                if (o.note != null) Text('${tr.t('checkout.note')}: ${o.note}', style: const TextStyle(color: Color(0xFF4A4F63))),
                Text('${tr.t('orders.channel')}: ${tr.t('channel.${o.channel}')}', style: const TextStyle(color: Color(0xFF6B7085), fontSize: 12.5)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w600)),
        ]),
      );
}

class StatusChip extends ConsumerWidget {
  const StatusChip({super.key, required this.status, this.label});
  final String status;
  final String? label;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final (bg, fg) = switch (status) {
      'new' => (const Color(0xFFE8EEFF), const Color(0xFF1D3BA8)),
      'processing' => (const Color(0xFFFFF4DB), const Color(0xFF8A5A00)),
      'shipped' => (const Color(0xFFE5F4FF), const Color(0xFF0B6AA8)),
      'delivered' => (const Color(0xFFE5F6EA), const Color(0xFF1E7B34)),
      'cancelled' => (const Color(0xFFFDECEC), kSaleRed),
      _ => (const Color(0xFFEDEFF5), const Color(0xFF4A4F63)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(statusLabel(tr, status, label), style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12.5)),
    );
  }
}

// ---------------------------------------------------------------------
// تتبع الطلب (رقم + رمز التتبع). الرمز يأتي من الطلبات المحفوظة على الجهاز أو يُلصق يدوياً.
// ---------------------------------------------------------------------
class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key, this.number, this.token});
  final int? number;
  final String? token;
  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> {
  late final _number = TextEditingController(text: widget.number?.toString() ?? '');
  late final _token = TextEditingController(text: _initialToken());
  StoreOrder? _order;
  Object? _error;
  bool _loading = false;

  String _initialToken() {
    if (widget.token != null) return widget.token!;
    if (widget.number == null) return '';
    return ref.read(savedOrdersProvider).where((o) => o.number == widget.number).firstOrNull?.token ?? '';
  }

  @override
  void initState() {
    super.initState();
    if (_number.text.isNotEmpty && _token.text.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _track());
  }

  @override
  void dispose() {
    _number.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _track() async {
    final n = int.tryParse(_number.text.trim());
    final t = _token.text.trim();
    if (n == null || t.isEmpty) {
      setState(() => _error = null);
      showSnack(context, ref.read(trProvider).t('track.need_both'), error: true);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final o = await ref.read(storeApiProvider).track(n, t);
      if (mounted) setState(() => _order = o);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _order = null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final saved = ref.watch(savedOrdersProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr.t('track.title')),
        actions: [if (_order != null) IconButton(tooltip: tr.t('common.refresh'), onPressed: _loading ? null : _track, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: MaxWidth(
        max: 720,
        child: RefreshIndicator(
          onRefresh: _track,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_order == null) ...[
                if (saved.isNotEmpty) ...[
                  Text(tr.t('track.saved'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final s in saved.take(10))
                        ActionChip(
                          label: Text('#${s.number}'),
                          onPressed: () {
                            _number.text = '${s.number}';
                            _token.text = s.token;
                            _track();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _number,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: tr.t('track.number'), prefixIcon: const Icon(Icons.tag_rounded)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _token,
                  decoration: InputDecoration(labelText: tr.t('track.token'), helperText: tr.t('track.token_help'), prefixIcon: const Icon(Icons.key_rounded)),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _loading ? null : _track, child: Text(_loading ? tr.t('common.loading') : tr.t('track.go'))),
              ],
              if (_loading && _order == null) const LoadingView(),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 16), child: ErrorView(error: _error!, onRetry: _track)),
              if (_order != null) OrderView(order: _order!),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// طلباتي: طلبات الحساب من الخادم (للمسجّل) + الطلبات المحفوظة على هذا الجهاز
// ---------------------------------------------------------------------
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final session = ref.watch(sessionProvider);
    final saved = ref.watch(savedOrdersProvider);
    final remote = ref.watch(myOrdersProvider);
    final cur = ref.watch(currencyProvider);

    final remoteNumbers = remote.value?.map((o) => o.number).toSet() ?? const <int>{};
    final localOnly = saved.where((s) => !remoteNumbers.contains(s.number)).toList();

    Widget orderCard(StoreOrder o) => Card(
          child: ListTile(
            onTap: () => context.push('/order', extra: o),
            title: Row(children: [
              Expanded(child: Text(tr.t('orders.number', {'n': o.number}), style: const TextStyle(fontWeight: FontWeight.w800))),
              StatusChip(status: o.status, label: o.statusLabel),
            ]),
            subtitle: Text('${o.at ?? ''} · ${tr.t('orders.items_count', {'n': o.itemsCount})} · ${money(o.total, cur)}'),
          ),
        );

    final children = <Widget>[
      if (session.loggedIn)
        ...remote.when(
          loading: () => [const LoadingView()],
          error: (e, _) => [ErrorView(error: e, onRetry: () => ref.invalidate(myOrdersProvider))],
          data: (list) => [for (final o in list) Padding(padding: const EdgeInsets.only(bottom: 8), child: orderCard(o))],
        ),
      if (localOnly.isNotEmpty) ...[
        Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 6), child: Text(tr.t('orders.on_device'), style: const TextStyle(fontWeight: FontWeight.w800))),
        for (final s in localOnly)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(tr.t('orders.number', {'n': s.number}), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(s.at),
                trailing: Text(tr.t('done.track'), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
                onTap: () => context.push('/track?number=${s.number}', extra: s.token),
              ),
            ),
          ),
      ],
    ];

    final empty = (!session.loggedIn || (remote.hasValue && remote.value!.isEmpty)) && localOnly.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(tr.t('orders.title'))),
      body: empty
          ? MessageView(
              icon: Icons.receipt_long_outlined,
              title: tr.t('orders.empty'),
              subtitle: session.loggedIn ? null : tr.t('orders.login_hint'),
              actionLabel: session.loggedIn ? tr.t('cart.browse') : tr.t('account.login'),
              onAction: () => session.loggedIn ? context.go('/home') : context.push('/login'),
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(myOrdersProvider),
              child: MaxWidth(max: 820, child: ListView(padding: const EdgeInsets.all(12), children: children)),
            ),
    );
  }
}

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.order});
  final StoreOrder? order;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final o = order;
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? tr.t('orders.title') : tr.t('orders.number', {'n': o.number}))),
      body: o == null
          ? MessageView(icon: Icons.receipt_long_outlined, title: tr.t('err.not_found'))
          : MaxWidth(max: 720, child: ListView(padding: const EdgeInsets.all(16), children: [OrderView(order: o)])),
    );
  }
}
