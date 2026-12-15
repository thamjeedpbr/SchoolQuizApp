// `pages/app/subscription.vue` (+ `useRazorpay.ts`) - what this family is on,
// and what the alternatives cost.
//
// Buying differs from the web on purpose. Apple and Google require their own
// billing for digital subscriptions sold inside an app, so unless
// `AppConfig.inAppCheckout` is on:
//   - Android: each plan card sends the parent to the website to choose there.
//   - iOS: no purchase button or link at all (Apple rejects buttons that lead
//     to an outside purchase) - only a neutral note.

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../config.dart';
import '../../models/models.dart';
import '../../services/features.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/subscription/subscription_checkout_sheet.dart';
import '../../widgets/subscription/subscription_countdown.dart';
import '../../widgets/subscription/subscription_plan_card.dart';
import '../../widgets/ui/ui.dart';

enum _BuyMode { inApp, website, none }

/// The web's CheckoutState; `paying` belongs to a native gateway this build lacks.
enum _Checkout { idle, starting, verifying }

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.unlock});
  final String? unlock;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  late final ApiClient _api = context.read<ApiClient>();
  late final AppLifecycleListener _lifecycle;

  SubscriptionStanding? _standing;
  List<Plan> _plans = [];

  /// The FREE plan: listed, never sold. Its features are what a lapsed family keeps.
  Plan? _freePlan;
  bool _loading = true;

  String? _paid;
  _Checkout _checkout = _Checkout.idle;
  String? _checkoutError;

  static _BuyMode get _mode {
    if (AppConfig.inAppCheckout) return _BuyMode.inApp;
    return defaultTargetPlatform == TargetPlatform.iOS ? _BuyMode.none : _BuyMode.website;
  }

  /// `?unlock=timed_quiz` - the child tapped a padlock to get here.
  String? get _unlock => Feature.isFeature(widget.unlock) ? widget.unlock : null;

  @override
  void initState() {
    super.initState();
    _load();
    // Back from the website: re-read what the family is on, and the padlocks.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_mode == _BuyMode.website) _reload();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    await _load();
    if (mounted) await context.read<AuthService>().refreshAccount().then((_) {}, onError: (_) {});
  }

  Future<void> _load() async {
    // Either may fail without hiding the other, as `Promise.allSettled`.
    Future<(bool, Object?)> settle(Future<Object?> f) =>
        f.then<(bool, Object?)>((v) => (true, v), onError: (Object _) => (false, null));

    final results = await Future.wait([settle(_api.get('subscription')), settle(_api.get('plans'))]);
    if (!mounted) return;

    setState(() {
      final (mineOk, mine) = results[0];
      if (mineOk) {
        final m = asMap(mine);
        _standing = m == null ? null : SubscriptionStanding.fromJson(m);
      }
      final (listOk, list) = results[1];
      if (listOk && list is List) {
        final all = asList(list, Plan.fromJson);
        _plans = all.where((p) => !p.isTrial && !p.isFree).toList();
        _freePlan = all.where((p) => p.isFree).firstOrNull;
      }
      _loading = false;
    });
  }

  // --- Status ---------------------------------------------------------------

  UiTone get _tone {
    final s = _standing;
    if (s == null || !s.isEntitled) return UiTone.wrong;
    return s.isTrialing ? UiTone.accent : UiTone.correct;
  }

  /// Entitlement is computed from the date and is the thing actually true, so
  /// it wins the label over a stale stored status.
  String get _statusLabel {
    final s = _standing;
    if (s == null) return 'None';
    if (!s.isEntitled) return s.trialEndsAt != null && s.plan?.code == 'TRIAL' ? 'Trial ended' : 'Ended';
    return s.statusLabel;
  }

  /// The moment access stops. Null when there is nothing to count down to.
  String? get _ends => (_standing?.isEntitled ?? false) ? _standing!.endsAt : null;

  /// Null when the countdown says it better.
  String? get _headline {
    final s = _standing;
    if (s == null) return 'No plan';
    if (!s.isEntitled) return 'Your plan has ended';
    return _ends != null ? null : '${s.daysRemaining} days left';
  }

  String get _summary {
    final price = _standing?.price;
    return [_headline, price?.amountDisplay, price?.periodLabel].nonNulls.where((s) => s.isNotEmpty).join(' · ');
  }

  List<String> get _freeLabels =>
      (_freePlan?.features ?? const <String>[]).where((f) => f != Feature.premiumQuestions).map(Features.label).toList();

  // --- Buying ---------------------------------------------------------------

  Future<void> _openWebsite() async {
    await launchUrl(Uri.parse('${AppConfig.siteUrl}/app/subscription'), mode: LaunchMode.externalApplication);
  }

  /// In-app checkout only: tapping a cadence opens the confirmation sheet.
  Future<void> _choose(Plan plan, int priceId) async {
    final price = plan.prices.where((p) => p.id == priceId).firstOrNull;
    if (price == null) return;

    final children = context.read<AuthStore>().students.length;
    final extra = await showSubscriptionCheckoutSheet(context, plan: plan, price: price, children: children);
    if (extra == null || !mounted) return;

    await _buy(priceId, extra);
  }

  Future<void> _buy(int priceId, int extraStudents) async {
    setState(() {
      _paid = null;
      _checkoutError = null;
      _checkout = _Checkout.starting;
    });

    try {
      final order = CheckoutOrder.fromJson(asMap(await _api.post(
            'subscription/checkout',
            body: {'plan_price_id': priceId, 'extra_students': extraStudents},
          )) ??
          const {});

      // A native Razorpay SDK would be wired here: open its checkout with
      // order.key / order.orderId / order.amount / order.currency, then POST
      // `subscription/confirm` with razorpay_order_id, razorpay_payment_id and
      // razorpay_signature, replace _standing with the response, set _paid to
      // 'Thank you — your plan is active.' and refresh the account so the
      // padlocks come off. No payment SDK ships in this app, so it stops here.
      debugPrint('Checkout order ${order.orderId} created; no native gateway is wired.');
      throw StateError('Checkout is not available just now.');
    } on ApiError catch (e) {
      if (mounted) setState(() => _checkoutError = e.message);
    } on StateError catch (e) {
      if (mounted) setState(() => _checkoutError = e.message);
    } catch (_) {
      if (mounted) setState(() => _checkoutError = 'Could not start the payment.');
    } finally {
      if (mounted) setState(() => _checkout = _Checkout.idle);
    }
  }

  // --- UI -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final unlock = _unlock;
    const gap = SizedBox(height: 24);

    return AppPage(
      onRefresh: _load,
      children: [
        const SizedBox(height: 16),
        const AppHeroHeader(title: 'Your plan', subtitle: 'What you have, and how long is left.', back: true),
        gap,
        if (_paid != null) ...[UiAlert(_paid, tone: UiAlertTone.success), gap]
        else if (unlock != null) ...[_unlockBanner(unlock), gap],
        if (_loading) ...[
          const UiSkeleton(height: 160, radius: AppRadii.card),
          const SizedBox(height: 16),
          const UiSkeleton(height: 224, radius: AppRadii.card),
        ] else ...[
          _standingCard(),
          if (_plans.isNotEmpty) ...[gap, ..._plansSection()],
        ],
      ],
    );
  }

  /// Why the child is here. Pink and a padlock: an invitation, read first.
  Widget _unlockBanner(String unlock) {
    final style = AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink800);
    final rest = _mode == _BuyMode.none
        ? ' is part of a paid plan. A parent can add it from the family account.'
        : ' is part of a paid plan. Pick a plan below to unlock it.';

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.pink50,
          borderRadius: AppRadii.cardBorder,
          border: Border.all(color: AppColors.pink200, width: 2),
        ),
        child: Row(
          children: [
            const UiLockBadge(),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: Features.label(unlock), style: style.copyWith(color: AppColors.pink700)),
                  TextSpan(text: rest),
                ]),
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _standingCard() {
    final s = _standing;
    final warn = AppText.body(size: 14, color: AppColors.accent600);

    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s?.plan?.name ?? 'No plan', style: AppText.display(size: 20, color: AppColors.ink900)),
              UiChip(_statusLabel, tone: _tone),
            ],
          ),
          if (_summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(_summary, style: AppText.body(size: 14, color: AppColors.ink500)),
          ],
          if (_ends != null) ...[
            const SizedBox(height: 16),
            Text('Time left', style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.ink500)),
            const SizedBox(height: 8),
            SubscriptionCountdown(key: ValueKey(_ends), endsAt: _ends!, onEnded: _reload),
            const SizedBox(height: 8),
            Text(
              'Active until ${DateFormat('d MMM y').format(DateTime.parse(_ends!).toLocal())}',
              style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.ink500),
            ),
          ],
          // A lapsed family keeps the free features. Say which, plainly.
          if (s != null && !s.isEntitled) ...[
            const SizedBox(height: 20),
            UiAlert(
              null,
              tone: UiAlertTone.warning,
              child: _freeLabels.isNotEmpty
                  ? Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'You can still use '),
                        TextSpan(text: _freeLabels.join(', '), style: const TextStyle(fontWeight: FontWeight.w700)),
                        const TextSpan(
                          text: ' for free, and everything you have earned is safe. Choose a plan to unlock the rest.',
                        ),
                      ]),
                      style: warn,
                    )
                  : Text('Everything you have earned is safe. Renew to start answering again.', style: warn),
            ),
          ] else if (s?.isTrialing ?? false) ...[
            const SizedBox(height: 20),
            const UiAlert(
              'Your free trial covers everything. Nothing is charged, and no card is needed.',
              tone: UiAlertTone.info,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _plansSection() {
    final mode = _mode;
    final busy = _checkout != _Checkout.idle;
    final note = AppText.body(size: 12, color: AppColors.ink400);

    Widget? footer() => switch (mode) {
          _BuyMode.website => UiButton(
              label: 'Choose on hywill website',
              variant: UiButtonVariant.secondary,
              block: true,
              trailing: const Icon(Icons.open_in_new_rounded),
              onPressed: _openWebsite,
            ),
          _ => null,
        };

    return [
      Text('Plans', style: AppText.display(size: 18, color: AppColors.ink900)),
      const SizedBox(height: 4),
      Text(
        'One plan covers one student.',
        style: AppText.body(size: 14, color: AppColors.ink500),
      ),
      const SizedBox(height: 12),
      for (final (i, plan) in _plans.indexed) ...[
        if (i > 0) const SizedBox(height: 16),
        SubscriptionPlanCard(
          plan: plan,
          current: _standing?.plan?.id == plan.id,
          busy: busy,
          free: _freePlan?.features ?? const [],
          unlock: _unlock,
          onBuy: mode == _BuyMode.inApp ? (priceId) => _choose(plan, priceId) : null,
          footer: footer(),
        ),
      ],
      if (_checkout != _Checkout.idle)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(
            liveRegion: true,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const UiSpinner(size: 16),
                const SizedBox(width: 8),
                Text(
                  _checkout == _Checkout.verifying ? 'Confirming your payment…' : 'Opening the payment page…',
                  style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink500),
                ),
              ],
            ),
          ),
        )
      else if (_checkoutError != null)
        Padding(padding: const EdgeInsets.only(top: 16), child: UiAlert(_checkoutError, tone: UiAlertTone.warning)),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          switch (mode) {
            _BuyMode.inApp => 'Payments are taken by Razorpay. Your card details never reach this app.',
            _BuyMode.website => 'Plans are bought on the Hywill website. Your card details never reach this app.',
            _BuyMode.none => 'Plans are managed by a parent from the family account.',
          },
          textAlign: TextAlign.center,
          style: note,
        ),
      ),
    ];
  }
}
