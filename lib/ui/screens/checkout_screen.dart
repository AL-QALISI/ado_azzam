// إتمام الطلب: بيانات العميل والعنوان (والموقع إن طلبه وضع التوصيل)، ثم اختيار القناة
// «إرسال الطلب عبر واتساب» (أخضر) أو «إرسال الطلب للتطبيق» (كحلي) حسب ما شغّله صاحب المتجر.
// الخادم يتحقق من كل شيء ويحسب الإجمالي؛ رسائل رفضه تُعرض كما هي.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/location.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'cart_screen.dart' show QuoteSummary;

/// ما تمرره شاشة الإتمام لشاشة التأكيد
class OrderDoneArgs {
  final PlacedOrder order;
  final String channel;
  final bool whatsappOpened;
  const OrderDoneArgs(this.order, this.channel, {this.whatsappOpened = false});
}

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: ref.read(sessionProvider).customer?.name ?? '');
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _district = TextEditingController();
  final _details = TextEditingController();
  final _note = TextEditingController();
  int? _addressId; // عنوان محفوظ (للمسجّل)
  bool _sending = false;
  bool _locating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final addrs = ref.read(sessionProvider).customer?.addresses ?? const [];
    if (addrs.isNotEmpty) _addressId = (addrs.where((a) => a.isDefault).firstOrNull ?? addrs.first).id;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _city, _district, _details, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _locate() async {
    final tr = ref.read(trProvider);
    setState(() => _locating = true);
    final r = await currentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (r.ok) {
      ref.read(locationProvider.notifier).set((r.lat!, r.lng!));
      showSnack(context, tr.t('loc.done'));
    } else {
      showSnack(context, tr.t(locationFailureKey(r.failure!)), error: true);
    }
  }

  Future<void> _submit() async {
    final tr = ref.read(trProvider);
    final cfg = ref.read(configProvider).value ?? const StoreConfig();
    final session = ref.read(sessionProvider);
    if (cfg.requireLogin && !session.loggedIn) {
      showSnack(context, tr.t('checkout.login_required'), error: true);
      context.push('/login');
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;

    final channels = [if (cfg.whatsappOrders) 'whatsapp', if (cfg.appOrders) 'app'];
    if (channels.isEmpty) {
      setState(() => _error = tr.t('cart.ordering_off'));
      return;
    }
    final channel = channels.length == 1 ? channels.first : await _chooseChannel(tr);
    if (channel == null || !mounted) return;
    await _place(channel);
  }

  Future<String?> _chooseChannel(Tr tr) => showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr.t('checkout.choose_channel'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const Key('channel-whatsapp'),
                  style: FilledButton.styleFrom(backgroundColor: kWhatsAppGreen, minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.pop(c, 'whatsapp'),
                  icon: const Icon(Icons.chat_rounded),
                  label: Text(tr.t('checkout.send_whatsapp')),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('channel-app'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.pop(c, 'app'),
                  icon: const Icon(Icons.send_rounded),
                  label: Text(tr.t('checkout.send_app')),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _place(String channel) async {
    final tr = ref.read(trProvider);
    final type = ref.read(orderTypeProvider);
    final loc = ref.read(locationProvider);
    final session = ref.read(sessionProvider);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final placed = await ref.read(storeApiProvider).placeOrder(
            channel: channel,
            items: [for (final l in ref.read(cartProvider)) l.ref],
            coupon: ref.read(couponProvider),
            type: type,
            name: _name.text,
            phone: session.loggedIn && (session.customer?.phoneVerified ?? false) ? null : _phone.text,
            addressId: type == 'delivery' ? _addressId : null,
            address: type == 'delivery' && _addressId == null
                ? {
                    'city': _city.text.trim(),
                    'district': _district.text.trim(),
                    'details': _details.text.trim(),
                    if (loc != null) 'lat': loc.$1,
                    if (loc != null) 'lng': loc.$2,
                  }
                : null,
            note: _note.text,
          );
      ref.read(savedOrdersProvider.notifier).add(placed.number, placed.token);
      ref.read(cartProvider.notifier).clear();
      ref.read(couponProvider.notifier).set(null);
      if (session.loggedIn) ref.invalidate(myOrdersProvider);
      var opened = false;
      if (channel == 'whatsapp' && placed.whatsappUrl != null) opened = await openUrl(placed.whatsappUrl!);
      if (!mounted) return;
      context.go('/order-done', extra: OrderDoneArgs(placed, channel, whatsappOpened: opened));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = errorText(tr, e));
      if (e.body?['quote'] != null) ref.invalidate(quoteProvider);
      if (e.status == 401) context.push('/login');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final cfg = ref.watch(configProvider).value ?? const StoreConfig();
    final session = ref.watch(sessionProvider);
    final quote = ref.watch(quoteProvider);
    final type = ref.watch(orderTypeProvider);
    final loc = ref.watch(locationProvider);
    final lines = ref.watch(cartProvider);
    final addrs = session.customer?.addresses ?? const <CustomerAddress>[];
    final phoneKnown = session.loggedIn && (session.customer?.phoneVerified ?? false);

    if (lines.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(tr.t('checkout.title'))),
        body: MessageView(icon: Icons.shopping_bag_outlined, title: tr.t('cart.empty'), actionLabel: tr.t('cart.browse'), onAction: () => context.go('/home')),
      );
    }

    String? req(String? v) => (v == null || v.trim().isEmpty) ? tr.t('form.required') : null;

    return Scaffold(
      appBar: AppBar(title: Text(tr.t('checkout.title'))),
      body: Form(
        key: _form,
        child: MaxWidth(
          max: 720,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (cfg.requireLogin && !session.loggedIn)
                Card(
                  color: const Color(0xFFFFF6DD),
                  child: ListTile(
                    leading: const Icon(Icons.login_rounded),
                    title: Text(tr.t('checkout.login_required')),
                    trailing: TextButton(onPressed: () => context.push('/login'), child: Text(tr.t('account.login'))),
                  ),
                ),
              _section(tr.t('checkout.your_info')),
              TextFormField(
                key: const Key('f-name'),
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: tr.t('checkout.name'), hintText: tr.t('checkout.name_hint'), prefixIcon: const Icon(Icons.person_outline)),
                validator: req,
              ),
              const SizedBox(height: 10),
              if (phoneKnown)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined, color: Color(0xFF1E8E3E)),
                  title: Text(session.customer?.phone ?? ''),
                  subtitle: Text(tr.t('checkout.phone_verified')),
                )
              else
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _phone,
                  builder: (context, v, _) {
                    final intl = intlPhone(v.text, cfg.countryCode);
                    return TextFormField(
                      key: const Key('f-phone'),
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: tr.t('checkout.phone'),
                        hintText: tr.t('checkout.phone_hint'),
                        prefixIcon: const Icon(Icons.phone_outlined),
                        prefixText: cfg.countryCode.isEmpty ? null : '+${cfg.countryCode} ',
                        helperText: v.text.trim().isEmpty ? null : (intl == null ? tr.t('checkout.phone_check') : tr.t('checkout.phone_intl', {'phone': intl})),
                      ),
                      validator: req,
                    );
                  },
                ),
              if (type == 'delivery') ...[
                _section(tr.t('checkout.address')),
                if (addrs.isNotEmpty)
                  RadioGroup<int?>(
                    groupValue: _addressId,
                    onChanged: (v) => setState(() => _addressId = v),
                    child: Column(
                      children: [
                        for (final a in addrs)
                          RadioListTile<int?>(contentPadding: EdgeInsets.zero, value: a.id, title: Text(a.label), subtitle: a.summary.isEmpty ? null : Text(a.summary)),
                        RadioListTile<int?>(contentPadding: EdgeInsets.zero, value: null, title: Text(tr.t('checkout.new_address'))),
                      ],
                    ),
                  ),
                if (_addressId == null) ...[
                  TextFormField(
                    key: const Key('f-city'),
                    controller: _city,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr.t('checkout.city'), hintText: tr.t('checkout.city_hint')),
                    validator: req,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _district,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: tr.t('checkout.district'), hintText: tr.t('checkout.district_hint')),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const Key('f-details'),
                    controller: _details,
                    maxLines: 2,
                    decoration: InputDecoration(labelText: tr.t('checkout.details'), hintText: tr.t('checkout.details_hint')),
                    validator: req,
                  ),
                  if (cfg.needsLocation) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _locating ? null : _locate,
                      icon: _locating
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(loc == null ? Icons.my_location_rounded : Icons.check_circle_rounded, color: loc == null ? null : const Color(0xFF1E8E3E)),
                      label: Text(loc == null ? tr.t('checkout.use_location') : tr.t('checkout.location_set')),
                    ),
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr.t('checkout.location_why'), style: const TextStyle(fontSize: 12, color: Color(0xFF6B7085)))),
                  ],
                ],
              ],
              _section(tr.t('checkout.note')),
              TextFormField(controller: _note, maxLines: 2, maxLength: 300, decoration: InputDecoration(hintText: tr.t('checkout.note_hint'))),
              _section(tr.t('checkout.summary')),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: quote.value == null
                      ? (quote.hasError ? Text(errorText(tr, quote.error!), style: const TextStyle(color: kSaleRed)) : const Center(child: CircularProgressIndicator()))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final e in quote.value!.errors)
                              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $e', style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600))),
                            QuoteSummary(quote: quote.value!),
                          ],
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr.t('checkout.payment_note'), style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7085))),
              ),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!, key: const Key('checkout-error'), style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('place-order'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _sending || !(quote.value?.ok ?? false) || !cfg.canOrder ? null : _submit,
                icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_rounded),
                label: Text(_sending ? tr.t('common.sending') : tr.t('checkout.place')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      );
}
