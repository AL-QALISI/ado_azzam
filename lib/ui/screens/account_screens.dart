// الحساب: الدخول برقم الجوال (رمز تحقق من الخادم)، المفضلة، عناويني، الإعدادات (اللغة).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_config.dart';
import '../../core/location.dart';
import '../../core/mobile.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'cart_screen.dart' show confirmDialog;

// ---------------------------------------------------------------------
// الحساب
// ---------------------------------------------------------------------
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(sessionProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final s = ref.watch(sessionProvider);
    final cs = Theme.of(context).colorScheme;

    Widget tile(IconData icon, String title, VoidCallback onTap, {Widget? trailing, Key? key}) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(key: key, leading: Icon(icon, color: cs.primary), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), trailing: trailing ?? const Icon(Icons.chevron_right_rounded), onTap: onTap),
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr.t('nav.account'))),
      body: MaxWidth(
        max: 720,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: cs.primary,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(radius: 28, backgroundColor: Colors.white24, child: Icon(s.loggedIn ? Icons.person_rounded : Icons.person_outline_rounded, color: Colors.white, size: 30)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.loggedIn ? (s.customer?.name ?? tr.t('account.hello')) : tr.t('account.guest'),
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          Text(s.loggedIn ? (s.customer?.phone ?? '') : tr.t('account.guest_hint'), style: const TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                    if (!s.loggedIn)
                      // ملتصق بالطرف بعرضه الطبيعي كما كان، ومع الخط المكبّر لا يتجاوز 40% من الشاشة ويلتف نصه
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.4),
                        child: FilledButton(
                          key: const Key('login-btn'),
                          style: FilledButton.styleFrom(backgroundColor: cs.secondary, foregroundColor: AppColors.textPrimary),
                          onPressed: () => context.push('/login'),
                          child: Text(tr.t('account.login'), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            tile(Icons.receipt_long_outlined, tr.t('orders.title'), () => context.push('/orders')),
            tile(Icons.local_shipping_outlined, tr.t('track.title'), () => context.push('/track')),
            if (s.loggedIn) tile(Icons.location_on_outlined, tr.t('addr.title'), () => context.push('/addresses')),
            tile(Icons.favorite_border_rounded, tr.t('nav.favorites'), () => context.go('/favorites')),
            tile(Icons.language_rounded, tr.t('settings.language'), () => context.push('/settings'), trailing: Text(tr.isAr ? 'العربية' : 'English')),
            if (ref.watch(whatsappProvider).isNotEmpty)
            tile(Icons.chat_outlined, tr.t('wa.chat'), () async {
              final ok = await openWhatsApp(ref.read(whatsappProvider), '');
              if (!ok && context.mounted) showSnack(context, tr.t('wa.cannot_open'), error: true);
            }, trailing: const Icon(Icons.open_in_new_rounded, size: 18)),
            tile(Icons.settings_outlined, tr.t('settings.title'), () => context.push('/settings')),
            if (s.loggedIn)
              tile(Icons.logout_rounded, tr.t('account.logout'), () async {
                final ok = await confirmDialog(context, tr, tr.t('account.logout_confirm'));
                if (ok) await ref.read(sessionProvider.notifier).logout();
              }, trailing: const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// الدخول: الجوال ← الرمز
// ---------------------------------------------------------------------
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  OtpRequest? _otp;
  String? _destination;
  bool _busy = false;
  String? _error;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startTimer(int s) {
    _timer?.cancel();
    setState(() => _wait = s);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _wait <= 1) {
        t.cancel();
        if (mounted) setState(() => _wait = 0);
        return;
      }
      setState(() => _wait--);
    });
  }

  Future<void> _request() async {
    final tr = ref.read(trProvider);
    if (_phone.text.trim().isEmpty) {
      setState(() => _error = tr.t('login.phone_required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cfg = await ref.read(configProvider.future);
      if (!mounted) return;
      final phone = cfg.phoneCountries == 'legacy'
          ? _phone.text.trim()
          : mobileE164(_phone.text, cfg.phoneCountries);
      if (phone == null) {
        setState(() => _error = tr.t('login.invalid_mobile', {'keys': cfg.phoneKeys}));
        return;
      }
      final r = await ref.read(sessionProvider.notifier).requestOtp(phone);
      _destination = phone;
      if (!mounted) return;
      setState(() => _otp = r);
      _startTimer(r.resendIn);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final tr = ref.read(trProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).verify(_destination!, _code.text.trim());
      if (!mounted) return;
      showSnack(context, tr.t('login.welcome'));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/account');
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// اسم القناة مترجماً من رمزها (whatsapp/sms)، وإلا تسمية الخادم
  String _via(OtpRequest otp) {
    final tr = ref.read(trProvider);
    final k = 'otp.via.${otp.method ?? ''}';
    final v = tr.t(k);
    return v != k ? v : (otp.channel ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    final otp = _otp;
    final cfg = ref.watch(configProvider).value ?? const StoreConfig();
    return Scaffold(
      appBar: AppBar(title: Text(tr.t('account.login'))),
      body: MaxWidth(
        max: 480,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Center(child: BrandLogo(size: 96)),
            const SizedBox(height: 8),
            Text(tr.t('brand.name'), key: const Key('login-brand-name'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.primary, height: 1.3)),
            Text(tr.t('brand.tagline'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
            const SizedBox(height: 18),
            Text(tr.t('login.title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(otp == null ? tr.t('login.subtitle') : tr.t('login.code_sent', {'to': otp.masked ?? _phone.text, 'via': _via(otp)}),
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, height: 1.5)),
            const SizedBox(height: 20),
            TextField(
              key: const Key('login-phone'),
              controller: _phone,
              enabled: otp == null && !_busy,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              maxLength: 20,
              decoration: InputDecoration(counterText: '', labelText: tr.t('checkout.phone'), helperText: cfg.phoneKeys, prefixIcon: const Icon(Icons.phone_outlined)),
            ),
            if (otp != null) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('login-code'),
                controller: _code,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                maxLength: 10,
                decoration: InputDecoration(labelText: tr.t('login.code'), prefixIcon: const Icon(Icons.password_rounded)),
              ),
              if (otp.devCode != null) Text(tr.t('login.dev_code', {'code': otp.devCode}), style: const TextStyle(color: AppColors.textMuted)),
            ],
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: kSaleRed, fontWeight: FontWeight.w600))),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : (otp == null ? _request : _verify),
              child: Text(_busy ? tr.t('common.loading') : (otp == null ? tr.t('login.send_code') : tr.t('login.verify'))),
            ),
            if (otp != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _otp = null;
                              _code.clear();
                            }),
                    child: Text(tr.t('login.change_phone')),
                  ),
                  TextButton(
                    onPressed: _busy || _wait > 0 ? null : _request,
                    child: Text(_wait > 0 ? tr.t('login.resend_in', {'s': _wait}) : tr.t('login.resend')),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// المفضلة (تتطلب تسجيل الدخول — محفوظة على الخادم فتتطابق مع الموقع)
// ---------------------------------------------------------------------
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final loggedIn = ref.watch(sessionProvider.select((s) => s.loggedIn));
    final favIds = ref.watch(sessionProvider.select((s) => s.favorites));
    final async = ref.watch(favoritesListProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr.t('nav.favorites'))),
      body: !loggedIn
          ? MessageView(
              icon: Icons.favorite_border_rounded,
              title: tr.t('fav.login_required'),
              actionLabel: tr.t('account.login'),
              onAction: () => context.push('/login'),
            )
          : async.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(favoritesListProvider)),
              data: (all) {
                // إزالة فورية لما أُلغي من المفضلة قبل إعادة التحميل
                final list = all.where((p) => favIds.contains(p.id)).toList();
                if (list.isEmpty) {
                  return MessageView(brand: true, icon: Icons.favorite_border_rounded, title: tr.t('fav.empty'), subtitle: tr.t('fav.empty_hint'), actionLabel: tr.t('cart.browse'), onAction: () => context.go('/home'));
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(favoritesListProvider),
                  child: LayoutBuilder(
                    builder: (context, box) => GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: productGridDelegate(context, width: box.maxWidth - 24, cols: gridColumns(box.maxWidth)),
                      itemCount: list.length,
                      itemBuilder: (_, i) => ProductGridCard(product: list[i]),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------
// عناويني (على الخادم: تحتاج موقعاً على الخريطة — نأخذه من «موقعي الحالي»)
// ---------------------------------------------------------------------
class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final s = ref.watch(sessionProvider);
    final list = s.customer?.addresses ?? const <CustomerAddress>[];
    return Scaffold(
      appBar: AppBar(title: Text(tr.t('addr.title'))),
      floatingActionButton: !s.loggedIn
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _AddressSheet()),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(tr.t('addr.add')),
            ),
      body: !s.loggedIn
          ? MessageView(icon: Icons.location_on_outlined, title: tr.t('err.login_required'), actionLabel: tr.t('account.login'), onAction: () => context.push('/login'))
          : list.isEmpty
              ? MessageView(brand: true, icon: Icons.location_on_outlined, title: tr.t('addr.empty'), subtitle: tr.t('addr.empty_hint'))
              : MaxWidth(
                  max: 720,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final a in list)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(a.isDefault ? Icons.home_rounded : Icons.location_on_outlined, color: Theme.of(context).colorScheme.primary),
                            title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: a.summary.isEmpty ? null : Text(a.summary),
                            trailing: IconButton(
                              tooltip: tr.t('common.delete'),
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () async {
                                final ok = await confirmDialog(context, tr, tr.t('addr.delete_confirm'));
                                if (!ok) return;
                                try {
                                  await ref.read(sessionProvider.notifier).deleteAddress(a.id);
                                } catch (e) {
                                  if (context.mounted) showSnack(context, errorText(tr, e), error: true);
                                }
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _AddressSheet extends ConsumerStatefulWidget {
  const _AddressSheet();
  @override
  ConsumerState<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends ConsumerState<_AddressSheet> {
  // نص افتراضي حقيقي قابل للتعديل (قاعدة 8)
  late final _label = TextEditingController(text: ref.read(trProvider).t('addr.default_label'));
  final _district = TextEditingController();
  final _details = TextEditingController();
  (double, double)? _loc;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _district.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final tr = ref.read(trProvider);
    setState(() => _busy = true);
    final r = await currentLocation();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _loc = (r.lat!, r.lng!);
        _error = null;
      } else {
        _error = tr.t(locationFailureKey(r.failure!));
      }
    });
  }

  Future<void> _save() async {
    final tr = ref.read(trProvider);
    if (_loc == null) {
      setState(() => _error = tr.t('addr.need_location'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).saveAddress(
            label: _label.text.trim().isEmpty ? tr.t('addr.default_label') : _label.text.trim(),
            district: _district.text.trim(),
            details: _details.text.trim(),
            lat: _loc!.$1,
            lng: _loc!.$2,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(tr, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(trProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.t('addr.add'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: _label, maxLength: 30, decoration: InputDecoration(labelText: tr.t('addr.label'), hintText: tr.t('addr.default_label'))),
          TextField(controller: _district, maxLength: 80, decoration: InputDecoration(counterText: '', labelText: tr.t('checkout.district'), hintText: tr.t('checkout.district_hint'))),
          const SizedBox(height: 10),
          TextField(controller: _details, maxLines: 2, maxLength: 150, decoration: InputDecoration(counterText: '', labelText: tr.t('checkout.details'), hintText: tr.t('checkout.details_hint'))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _locate,
            icon: Icon(_loc == null ? Icons.my_location_rounded : Icons.check_circle_rounded, color: _loc == null ? null : kSuccess),
            label: Text(_loc == null ? tr.t('checkout.use_location') : tr.t('checkout.location_set')),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: kSaleRed))),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _save, child: Text(tr.t('common.save'))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// الإعدادات: اللغة + معلومات
// ---------------------------------------------------------------------
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(trProvider);
    final code = ref.watch(langProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr.t('settings.title'))),
      body: MaxWidth(
        max: 720,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(tr.t('settings.language'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Card(
              child: RadioGroup<String>(
                groupValue: code,
                onChanged: (v) {
                  if (v != null) ref.read(langProvider.notifier).set(v);
                },
                child: const Column(
                  children: [
                    RadioListTile<String>(key: Key('lang-ar'), value: 'ar', title: Text('العربية')),
                    RadioListTile<String>(key: Key('lang-en'), value: 'en', title: Text('English')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(tr.t('settings.about'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  ListTile(leading: const Icon(Icons.storefront_outlined), title: Text(tr.pick(AppConfig.companyName, AppConfig.companyNameEn))),
                  ListTile(
                    leading: Icon(AppConfig.isConfigured ? Icons.cloud_done_outlined : Icons.cloud_off_outlined),
                    title: Text(AppConfig.isConfigured ? tr.t('settings.connected') : tr.t('settings.not_connected')),
                  ),
                  ListTile(leading: const Icon(Icons.info_outline_rounded), title: Text(tr.t('settings.version', {'v': '1.0.0'}))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
