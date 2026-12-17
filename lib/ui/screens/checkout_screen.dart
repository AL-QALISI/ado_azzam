// إتمام الطلب: بيانات العميل والعنوان (والموقع إن طلبه وضع التوصيل)، ثم اختيار القناة
// «إرسال الطلب عبر واتساب» (أخضر) أو «إرسال الطلب للتطبيق» (كحلي) حسب ما شغّله صاحب المتجر.
// الخادم يتحقق من كل شيء ويحسب الإجمالي؛ رسائل رفضه تُعرض كما هي.
// • عرض السعر يُعاد عند فتح الشاشة وقبل الإرسال، وإن تغيّر الإجمالي يُنبَّه العميل قبل الإرسال.
// • العنوان المحفوظ: إحداثياته هي التي تُرسل في عرض السعر (لا موقع الجهاز) فتطابق الرسوم الطلب.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/location.dart';
import '../../core/mobile.dart';
import '../../core/theme.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'cart_screen.dart' show QuoteSummary, confirmDialog;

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
  (double, double)? _deviceLoc; // «موقعي الحالي» للعنوان الجديد
  bool _sending = false;
  bool _locating = false;
  String? _error;
  bool _expiredNotice = false;

  @override
  void initState() {
    super.initState();
    final addrs = ref.read(sessionProvider).customer?.addresses ?? const [];
    if (addrs.isNotEmpty) _addressId = (addrs.where((a) => a.isDefault).firstOrNull ?? addrs.first).id;
    _deviceLoc = ref.read(locationProvider); // ربما حدّده العميل في السلة
    _expiredNotice = ref.read(sessionProvider.notifier).expired;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncLocation();
      ref.invalidate(quoteProvider); // عرض سعر جديد عند فتح الإتمام
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _city, _district, _details, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  CustomerAddress? get _selectedAddress {
    final addrs = ref.read(sessionProvider).customer?.addresses ?? const <CustomerAddress>[];
    return addrs.where((a) => a.id == _addressId).firstOrNull;
  }

  /// الإحداثيات المرسلة في عرض السعر: العنوان المحفوظ إن اختير (وله إحداثيات)، وإلا موقع الجهاز
  void _syncLocation() {
    final a = _selectedAddress;
    final loc = (a != null && a.lat != null && a.lng != null) ? (a.lat!, a.lng!) : _deviceLoc;
    if (ref.read(locationProvider) != loc) ref.read(locationProvider.notifier).set(loc);
  }

  Future<void> _locate() async {
    final tr = ref.read(trProvider);
    setState(() => _locating = true);
    final r = await currentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (r.ok) {
      _deviceLoc = (r.lat!, r.lng!);
      _syncLocation();
      showSnack(context, tr.t('loc.done'));
    } else {
      showSnack(context, tr.t(locationFailureKey(r.failure!)), error: true);
    }
  }

  /// الجوال كما سيُرسل فعلاً: بالصيغة الدولية برمز الدولة إن أمكن، وإلا كما كتبه العميل
  String? _phoneToSend(StoreConfig cfg) => cfg.phoneCountries == 'legacy'
      ? intlPhone(_phone.text, cfg.countryCode) ?? _phone.text.trim()
      : mobileE164(_phone.text, cfg.phoneCountries);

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
    // عرض سعر أخير قبل الإرسال: إن تغيّر الإجمالي (مخزون/سعر/كوبون) نُنبّه العميل
    if (!await _recheckTotal(tr)) return;
    if (!mounted) return;
    final channel = channels.length == 1 ? channels.first : await _chooseChannel(tr);
    if (channel == null || !mounted) return;
    await _place(channel);
  }

  Future<bool> _recheckTotal(Tr tr) async {
    final shown = ref.read(quoteProvider).value;
    final loc = ref.read(locationProvider);
    setState(() {
      _sending = true;
      _error = null;
    });
    Quote fresh;
    try {
      fresh = await ref.read(storeApiProvider).quote(
            [for (final l in ref.read(cartProvider)) l.ref],
            coupon: ref.read(couponProvider),
            type: ref.read(orderTypeProvider),
            lat: loc?.$1,
            lng: loc?.$2,
          );
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
      return false;
    } finally {
      if (mounted) setState(() => _sending = false); // قبل أي نافذة تنبيه
    }
    if (!mounted) return false;
    ref.invalidate(quoteProvider);
    if (!fresh.ok) {
      setState(() => _error = fresh.errors.isEmpty ? tr.t('err.unknown') : fresh.errors.join('\n'));
      return false;
    }
    if (shown != null && fresh.total != shown.total) {
      final cur = fresh.currency.isNotEmpty ? fresh.currency : ref.read(currencyProvider);
      return confirmDialog(context, tr, tr.t('checkout.total_changed', {'old': money(shown.total, cur), 'new': money(fresh.total, cur)}));
    }
    return true;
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
                  style: FilledButton.styleFrom(backgroundColor: kWhatsAppGreen, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52)),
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
    final cfg = ref.read(configProvider).value ?? const StoreConfig();
    final type = ref.read(orderTypeProvider);
    final session = ref.read(sessionProvider);
    final wasLoggedIn = session.loggedIn;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final useSaved = type == 'delivery' && _addressId != null;
      final placed = await ref.read(storeApiProvider).placeOrder(
            channel: channel,
            items: [for (final l in ref.read(cartProvider)) l.ref],
            coupon: ref.read(couponProvider),
            type: type,
            name: _name.text,
            phone: session.loggedIn && (session.customer?.phoneVerified ?? false) ? null : _phoneToSend(cfg),
            addressId: useSaved ? _addressId : null,
            address: type == 'delivery' && !useSaved
                ? {
                    'city': _city.text.trim(),
                    'district': _district.text.trim(),
                    'details': _details.text.trim(),
                    if (_deviceLoc != null) 'lat': _deviceLoc!.$1,
                    if (_deviceLoc != null) 'lng': _deviceLoc!.$2,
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
      // pushReplacement: زر الرجوع من التأكيد يعود للمتجر لا لشاشة إتمام فارغة
      context.pushReplacement('/order-done', extra: OrderDoneArgs(placed, channel, whatsappOpened: opened));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401 && wasLoggedIn) {
        // الجلسة انتهت على الخادم (مُسحت تلقائياً) ⇒ يظهر حقل الجوال، ويختار العميل الدخول أو الضيف
        setState(() {
          _expiredNotice = true;
          _addressId = null;
          _error = null;
        });
        _syncLocation();
      } else {
        setState(() => _error = errorText(tr, e));
        if (e.status == 401) context.push('/login');
      }
      if (e.body?['quote'] != null) ref.invalidate(quoteProvider);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  InputDecoration _dec(String label, String hint, {Widget? icon}) =>
      InputDecoration(labelText: label, hintText: hint, prefixIcon: icon, counterText: '');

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
    final selected = addrs.where((a) => a.id == _addressId).firstOrNull;
    final q = quote.value;
    final needLoc = q != null && q.needsLocation(modeNeedsLocation: cfg.needsLocation, hasLocation: loc != null);
    final showLocate = type == 'delivery' && (cfg.needsLocation || needLoc) && (selected == null || selected.lat == null);

    if (lines.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(tr.t('checkout.title'))),
        body: MessageView(brand: true, icon: Icons.shopping_bag_outlined, title: tr.t('cart.empty'), actionLabel: tr.t('cart.browse'), onAction: () => context.go('/home')),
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
              if (_expiredNotice && !session.loggedIn)
                Card(
                  key: const Key('session-expired'),
                  color: kNoticeBg,
                  child: ListTile(
                    leading: const Icon(Icons.lock_clock_outlined),
                    title: Text(cfg.requireLogin ? tr.t('checkout.session_expired_login') : tr.t('checkout.session_expired')),
                    trailing: TextButton(onPressed: () => context.push('/login'), child: Text(tr.t('account.login'))),
                  ),
                )
              else if (cfg.requireLogin && !session.loggedIn)
                Card(
                  color: kNoticeBg,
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
                maxLength: 80,
                textInputAction: TextInputAction.next,
                decoration: _dec(tr.t('checkout.name'), tr.t('checkout.name_hint'), icon: const Icon(Icons.person_outline)),
                validator: req,
              ),
              const SizedBox(height: 10),
              if (phoneKnown)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined, color: kSuccess),
                  title: Text(session.customer?.phone ?? '', textDirection: TextDirection.ltr),
                  subtitle: Text(tr.t('checkout.phone_verified')),
                )
              else
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _phone,
                  builder: (context, v, _) {
                    final intl = _phoneToSend(cfg);
                    return TextFormField(
                      key: const Key('f-phone'),
                      controller: _phone,
                      maxLength: 20,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      textDirection: TextDirection.ltr,
                      decoration: _dec(tr.t('checkout.phone'), cfg.phoneKeys, icon: const Icon(Icons.phone_outlined)).copyWith(
                        // النص المساعد = ما سيُرسل فعلاً (_phoneToSend)
                        helperText: v.text.trim().isEmpty ? cfg.phoneKeys : (intl == null ? tr.t('checkout.phone_check') : tr.t('checkout.phone_intl', {'phone': intl})),
                      ),
                      validator: (value) => cfg.phoneCountries == 'legacy' ? req(value) : _phoneToSend(cfg) == null
                          ? tr.t('login.invalid_mobile', {'keys': cfg.phoneKeys})
                          : null,
                    );
                  },
                ),
              if (type == 'delivery') ...[
                _section(tr.t('checkout.address')),
                if (addrs.isNotEmpty)
                  RadioGroup<int?>(
                    groupValue: _addressId,
                    onChanged: (v) {
                      setState(() => _addressId = v);
                      _syncLocation();
                    },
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
                    maxLength: 80,
                    textInputAction: TextInputAction.next,
                    decoration: _dec(tr.t('checkout.city'), tr.t('checkout.city_hint')),
                    validator: req,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _district,
                    maxLength: 80,
                    textInputAction: TextInputAction.next,
                    decoration: _dec(tr.t('checkout.district'), tr.t('checkout.district_hint')),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    key: const Key('f-details'),
                    controller: _details,
                    maxLength: 200,
                    maxLines: 2,
                    decoration: _dec(tr.t('checkout.details'), tr.t('checkout.details_hint')),
                    validator: req,
                  ),
                ],
                if (showLocate) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('checkout-locate'),
                    onPressed: _locating ? null : _locate,
                    icon: _locating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(_deviceLoc == null ? Icons.my_location_rounded : Icons.check_circle_rounded, color: _deviceLoc == null ? null : kSuccess),
                    label: Text(_deviceLoc == null ? tr.t('checkout.use_location') : tr.t('checkout.location_set')),
                  ),
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr.t('checkout.location_why'), style: const TextStyle(fontSize: 12, color: AppColors.textMuted))),
                ],
              ],
              _section(tr.t('checkout.note')),
              TextFormField(controller: _note, maxLines: 2, maxLength: 300, decoration: InputDecoration(hintText: tr.t('checkout.note_hint'))),
              _section(tr.t('checkout.summary')),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: q == null
                      ? (quote.hasError ? Text(errorText(tr, quote.error!), style: const TextStyle(color: kSaleRed)) : const Center(child: CircularProgressIndicator()))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final e in q.errors)
                              Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• $e', style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600))),
                            QuoteSummary(quote: q),
                            if (quote.isLoading) const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator(minHeight: 2)),
                          ],
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr.t('checkout.payment_note'), style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
              ),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kErrorBg, borderRadius: BorderRadius.circular(12)),
                  child: Text(_error!, key: const Key('checkout-error'), style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('place-order'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _sending || quote.isLoading || !(q?.ok ?? false) || !cfg.canOrder ? null : _submit,
                icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textPrimary)) : const Icon(Icons.check_rounded),
                label: Text(_sending ? tr.t('common.sending') : (needLoc ? tr.t('checkout.locate_first') : tr.t('checkout.place'))),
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
