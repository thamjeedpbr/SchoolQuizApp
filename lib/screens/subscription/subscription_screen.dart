// `pages/app/subscription.vue` (+ `useRazorpay.ts`) - what this family is on,
// and what the alternatives cost.
//
// Where a family pays depends on where they are:
//   - Android: in the app. Razorpay's native checkout opens over this screen,
//     and the app confirms the payment with `subscription/confirm` itself - the
//     same endpoint the website's checkout uses, so a payment is applied once
//     whichever way it arrives (the webhook remains the source of truth).
//     `--dart-define=IN_APP_CHECKOUT=false` sends them to the website instead.
//   - iOS: no purchase button or link at all (Apple requires its own billing
//     and rejects buttons that lead to an outside purchase) - a neutral note.
//   - Web build: the website, which has its own checkout.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/api_client.dart';
import '../../config.dart';
import '../../models/models.dart';
import '../../services/features.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/shared.dart';
import '../../widgets/subscription/subscription_checkout_sheet.dart';
import '../../widgets/subscription/subscription_countdown.dart';
import '../../widgets/subscription/subscription_plan_card.dart';
import '../../widgets/ui/ui.dart';

enum _BuyMode { inApp, website, none }

/// The web's CheckoutState: reserving the order, Razorpay's sheet open, confirming.
enum _Checkout { idle, starting, paying, verifying }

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

  /// Every child's own plan; only read when the account has several.
  List<ChildPlan> _family = const [];
  int? _managing;

  String? _paid;
  _Checkout _checkout = _Checkout.idle;
  String? _checkoutError;

  static _BuyMode get _mode {
    if (kIsWeb) return _BuyMode.website;
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => _BuyMode.none,
      TargetPlatform.android => AppConfig.inAppCheckout ? _BuyMode.inApp : _BuyMode.website,
      _ => _BuyMode.website,
    };
  }

  /// Razorpay's native checkout - created on the first purchase, cleared on dispose.
  Razorpay? _razorpay;

  /// `?unlock=timed_quiz` - the child tapped a padlock to get here.
  String? get _unlock => Feature.isFeature(widget.unlock) ? widget.unlock : null;

  @override
  void initState() {
    super.initState();
    // _reload, not _load: re-read the account too, so the padlocks agree with
    // what this screen says (a plan bought or ended while the app was open).
    _reload();
    // Back from the website: re-read what the family is on, and the padlocks.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_mode == _BuyMode.website) _reload();
    });
  }

  @override
  void dispose() {
    _razorpay?.clear();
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

    if (!context.read<AuthStore>().hasSeveralChildren) return;
    try {
      final rows = asList(await _api.get('subscriptions'), ChildPlan.fromJson);
      if (mounted) setState(() => _family = rows);
    } catch (_) {
      // The list is extra: the child on screen is already said above it.
    }
  }

  String? get _childName => _standing?.studentName ?? context.read<AuthStore>().student?.name;

  String? get _categoryName => _standing?.categoryName ?? context.read<AuthStore>().student?.examCategory?.name;

  /// "Adithya · LSS" - whose plan this screen is about.
  String get _forWhom {
    final code = _standing?.categoryCode ?? context.read<AuthStore>().student?.examCategory?.code;
    return [_childName, code].nonNulls.where((s) => s.isNotEmpty).join(' · ');
  }

  /// Another child's plan: switch to them - the screen remounts as that child.
  Future<void> _manage(int studentId) async {
    setState(() => _managing = studentId);
    try {
      await context.read<AuthService>().switchStudent(studentId);
    } catch (e) {
      if (mounted) setState(() => _checkoutError = errorText(e, 'Could not switch student.'));
    } finally {
      if (mounted) setState(() => _managing = null);
    }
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
    final extra = await showSubscriptionCheckoutSheet(
      context,
      plan: plan,
      price: price,
      children: children,
      forWhom: _forWhom,
    );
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

      final key = order.key;
      if (key == null || key.isEmpty || order.orderId.isEmpty) {
        throw StateError('Checkout is not available just now.');
      }
      if (!mounted) return;
      setState(() => _checkout = _Checkout.paying);

      final result = await _openRazorpay(order, key);
      if (!mounted) return;

      switch (result) {
        case _RazorpayCancelled():
          // Closing the sheet is a decision, not a failure.
          return;
        case _RazorpayFailed(:final message):
          setState(() => _checkoutError = message);
          return;
        case _RazorpayPaid(:final orderId, :final paymentId, :final signature):
          setState(() => _checkout = _Checkout.verifying);
          await _confirm(orderId, paymentId, signature);
      }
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

  /// Opens Razorpay's native sheet and waits for its one answer.
  Future<_RazorpayResult> _openRazorpay(CheckoutOrder order, String key) {
    final done = Completer<_RazorpayResult>();
    void settle(_RazorpayResult r) {
      if (!done.isCompleted) done.complete(r);
    }

    final razorpay = _razorpay ??= Razorpay();
    // Re-registered per purchase so each handler settles this attempt's Completer.
    razorpay.clear();
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      final paymentId = r.paymentId;
      final signature = r.signature;
      if (paymentId == null || signature == null) {
        settle(const _RazorpayFailed(
          'Your payment may have gone through, but we could not confirm it here. Give it a minute and pull to refresh.',
        ));
        return;
      }
      settle(_RazorpayPaid(r.orderId ?? order.orderId, paymentId, signature));
    });
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      settle(r.code == Razorpay.PAYMENT_CANCELLED
          ? const _RazorpayCancelled()
          : _RazorpayFailed(
              r.code == Razorpay.NETWORK_ERROR
                  ? 'The payment could not reach Razorpay. Check your connection and try again.'
                  : 'The payment did not go through. Nothing was charged - please try again.',
            ));
    });
    // A wallet app (Paytm, PhonePe...) took over. Its result comes back through
    // the webhook; re-read the plan when the family returns.
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {
      settle(const _RazorpayFailed(
        'Finish paying in your wallet app. Your plan turns on as soon as the payment reaches us - pull to refresh.',
      ));
    });

    final account = context.read<AuthStore>().account;
    razorpay.open({
      'key': key,
      'order_id': order.orderId,
      'amount': order.amount,
      'currency': order.currency,
      'name': 'Hywill Learning',
      'description': 'Subscription',
      // Prefilled from the account, so a parent is not typing their own email
      // into a card form on a phone - as the website does.
      'prefill': {
        'name': account?.name ?? '',
        'email': account?.email ?? '',
        'contact': account?.phone ?? '',
      },
      'theme': {'color': '#7C4DEE'},
    });

    return done.future;
  }

  /// Hands Razorpay's signed result to the server, which verifies it and
  /// applies the payment (idempotently - the webhook may get there first).
  Future<void> _confirm(String orderId, String paymentId, String signature) async {
    try {
      final standing = asMap(await _api.post('subscription/confirm', body: {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      }));
      if (!mounted) return;
      setState(() {
        if (standing != null) _standing = SubscriptionStanding.fromJson(standing);
        _paid = 'Thank you — your plan is active.';
      });
      // The padlocks come off now, not at the next cold start.
      await _reload();
    } catch (_) {
      // The money may well have left their account - the webhook will apply
      // it. Saying "try again" here would invite paying twice.
      if (mounted) {
        setState(() => _checkoutError =
            'Your payment went through, but we could not confirm it here. Give it a minute and pull to refresh.');
      }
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
        AppHeroHeader(
          title: 'Your plan',
          subtitle: context.watch<AuthStore>().hasSeveralChildren
              ? 'Each child has their own plan.'
              : 'What you have, and how long is left.',
          back: true,
        ),
        gap,
        if (_paid != null) ...[UiAlert(_paid, tone: UiAlertTone.success), gap]
        else if (unlock != null) ...[_unlockBanner(unlock), gap],
        if (_loading) ...[
          const UiSkeleton(height: 160, radius: AppRadii.card),
          const SizedBox(height: 16),
          const UiSkeleton(height: 224, radius: AppRadii.card),
        ] else ...[
          _standingCard(),
          gap,
          if (_plans.isNotEmpty)
            ..._plansSection()
          else
            UiAlert(
              'No plans are on sale${_categoryName == null ? '' : ' for $_categoryName'} yet. Check back soon.',
              tone: UiAlertTone.info,
            ),
          // A plain error from "Manage" when there are no plan cards to sit under.
          if (_plans.isEmpty && _checkoutError != null) ...[
            const SizedBox(height: 16),
            UiAlert(_checkoutError, tone: UiAlertTone.warning),
          ],
          if (_family.length > 1) ...[gap, ..._familySection()],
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
          Text(
            _forWhom.isEmpty ? 'Current plan' : 'Current plan · $_forWhom',
            style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.ink500),
          ),
          const SizedBox(height: 2),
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

  /// The rest of the family: each child pays for their own plan, so a parent
  /// sees them all in one place.
  List<Widget> _familySection() {
    final auth = context.read<AuthStore>();

    return [
      Text("Your children's plans", style: AppText.display(size: 18, color: AppColors.ink900)),
      const SizedBox(height: 12),
      for (final (i, row) in _family.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        UiCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              UiAvatar(
                name: row.studentName,
                gender: auth.students.where((c) => c.id == row.studentId).firstOrNull?.gender,
                size: UiAvatarSize.sm,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: 15, weight: FontWeight.w700, color: AppColors.ink900),
                    ),
                    Text(row.line, style: AppText.body(size: 12, color: AppColors.ink500)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (row.studentId == auth.student?.id)
                const UiChip('Now', tone: UiTone.brand)
              else
                UiButton(
                  label: 'Manage',
                  size: UiButtonSize.sm,
                  variant: UiButtonVariant.secondary,
                  loading: _managing == row.studentId,
                  disabled: _managing != null,
                  onPressed: () => _manage(row.studentId),
                ),
            ],
          ),
        ),
      ],
    ];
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
        '${_categoryName == null ? '' : 'Plans for $_categoryName. '}'
        'One plan covers one student${_childName == null ? '.' : ': $_childName.'}',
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
                  switch (_checkout) {
                    _Checkout.verifying => 'Confirming your payment…',
                    _Checkout.paying => 'Waiting for Razorpay…',
                    _ => 'Opening the payment page…',
                  },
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

/// What Razorpay's sheet answered.
sealed class _RazorpayResult {
  const _RazorpayResult();
}

final class _RazorpayPaid extends _RazorpayResult {
  const _RazorpayPaid(this.orderId, this.paymentId, this.signature);
  final String orderId;
  final String paymentId;
  final String signature;
}

final class _RazorpayCancelled extends _RazorpayResult {
  const _RazorpayCancelled();
}

final class _RazorpayFailed extends _RazorpayResult {
  const _RazorpayFailed(this.message);
  final String message;
}
