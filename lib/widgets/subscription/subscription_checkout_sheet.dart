// `components/subscription/SubscriptionCheckoutSheet.vue` - the last screen
// before the money: what is being bought, for how many children, and what it
// comes to. Only reachable on Android, where the app takes payment itself.
//
// Arithmetic in paise, formatted once at the end; nothing is re-priced beyond
// multiplying by a count the server validates again anyway.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// Paise to rupees, in the Indian grouping.
String rupees(int paise) => '₹${fmtNum((paise / 100).round())}';

/// Where a checkout is: reserving the order, Razorpay's sheet open, confirming.
enum CheckoutState { idle, starting, paying, verifying }

/// The last screen before the money. It stays open through the payment and says
/// which step it is on; it cannot be closed while a payment is in flight. It
/// closes itself once [pay] finishes - paid, dismissed or failed.
Future<void> showSubscriptionCheckoutSheet(
  BuildContext context, {
  required Plan plan,
  required PlanPrice price,
  required int children,
  required ValueListenable<CheckoutState> state,
  required Future<void> Function(int extraStudents) pay,
  String forWhom = '',
}) {
  return showUiSheet<void>(
    context,
    title: 'Confirm your plan',
    dismissible: false,
    builder: (_) =>
        _CheckoutBody(plan: plan, price: price, children: children, forWhom: forWhom, state: state, pay: pay),
  );
}

class _CheckoutBody extends StatefulWidget {
  const _CheckoutBody({
    required this.plan,
    required this.price,
    required this.children,
    required this.forWhom,
    required this.state,
    required this.pay,
  });
  final Plan plan;
  final PlanPrice price;
  final int children;

  /// The child and category this pays for - "Adithya · LSS".
  final String forWhom;
  final ValueListenable<CheckoutState> state;
  final Future<void> Function(int extraStudents) pay;

  @override
  State<_CheckoutBody> createState() => _CheckoutBodyState();
}

class _CheckoutBodyState extends State<_CheckoutBody> {
  /// Pre-filled to cover the children they already have - a default, not a floor.
  /// Nothing to add when extra students are not sold.
  late int _extra =
      widget.plan.extraStudentsAvailable ? (widget.children - widget.plan.includedStudents).clamp(0, 20) : 0;
  bool _sent = false;

  void _step(int by) => setState(() => _extra = (_extra + by).clamp(0, 20));

  Future<void> _pay() async {
    if (_sent) return;
    setState(() => _sent = true);
    final navigator = Navigator.of(context);
    await widget.pay(_extra);
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: widget.state, builder: (context, state, _) => _body(state));

  Widget _body(CheckoutState state) {
    final plan = widget.plan;
    final price = widget.price;
    final busy = _sent || state != CheckoutState.idle;
    final covered = plan.includedStudents + _extra;
    final extrasPaise = price.extraStudentAmount * _extra;
    final total = price.amount + extrasPaise;
    // What the discount takes off the whole order, extras included.
    final each = price.extraStudentAmount;
    final saved = (price.baseAmount ?? price.amount) -
        price.amount +
        ((price.baseExtraStudentAmount ?? each) - each) * _extra;
    final duration = price.months == 12 ? '1 year' : '${price.months} ${price.months == 1 ? 'month' : 'months'}';
    final label = AppText.body(size: 14, color: AppColors.ink500);
    final value = AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink800);

    Widget stepButton(String glyph, String semantics, VoidCallback? onTap) => Semantics(
          button: true,
          label: semantics,
          child: Opacity(
            opacity: onTap == null ? 0.4 : 1,
            child: Material(
              color: AppColors.white,
              shape: const CircleBorder(),
              elevation: 0,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: AppShadows.card),
                  alignment: Alignment.center,
                  child: Text(glyph, style: AppText.body(size: 20, weight: FontWeight.w800, color: AppColors.brand700)),
                ),
              ),
            ),
          ),
        );

    Widget row(Widget left, Widget right) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: left), const SizedBox(width: 16), right],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Steps(current: state == CheckoutState.paying || state == CheckoutState.verifying ? 1 : 0),
        const SizedBox(height: 16),
        // What is being bought, as one branded ticket.
        Container(
          padding: const EdgeInsets.all(16),
          decoration:
              BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.lift),
          child: row(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${price.periodLabel} plan',
                  style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.white.withValues(alpha: 0.75)),
                ),
                Text(plan.name, style: AppText.display(size: 20, color: AppColors.white)),
                const SizedBox(height: 4),
                Text(
                  'Adds $duration of access${widget.forWhom.isEmpty ? '' : ' for ${widget.forWhom}'}',
                  style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.white.withValues(alpha: 0.85)),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(price.amountDisplay, style: AppText.display(size: 24, color: AppColors.white)),
                if (price.hasDiscount && price.baseAmountDisplay != null)
                  Text(
                    price.baseAmountDisplay!,
                    style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.white.withValues(alpha: 0.6))
                        .copyWith(decoration: TextDecoration.lineThrough),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // A stepper, not a number field: no keyboard for adding one child.
        if (plan.extraStudentsAvailable) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.brand50, borderRadius: AppRadii.cardBorder),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Extra students', style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink900)),
                          Text(
                            '${plan.includedStudents} included · ${price.extraStudentDisplay} each',
                            style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                          ),
                        ],
                      ),
                    ),
                    stepButton('−', 'One fewer extra student', busy || _extra == 0 ? null : () => _step(-1)),
                    SizedBox(
                      width: 32,
                      child: Text('$_extra', textAlign: TextAlign.center, style: AppText.display(size: 18, color: AppColors.ink900)),
                    ),
                    stepButton('+', 'One more extra student', busy || _extra == 20 ? null : () => _step(1)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Covers $covered ${covered == 1 ? 'student' : 'students'}',
                  style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // Itemised, so the total is never a number from nowhere.
        row(Text('${plan.name} · ${price.periodLabel}', style: label), Text(price.amountDisplay, style: value)),
        if (_extra > 0) ...[
          const SizedBox(height: 8),
          row(
            Text('$_extra extra ${_extra == 1 ? 'student' : 'students'} × ${price.extraStudentDisplay}', style: label),
            Text(rupees(extrasPaise), style: value),
          ),
        ],
        if (saved > 0) ...[
          const SizedBox(height: 8),
          row(Text('Your discount', style: label), UiChip('You save ${rupees(saved)}', tone: UiTone.accent)),
        ],
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.only(top: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink200))),
          child: row(
            Text('Total today', style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink900)),
            Text(rupees(total), style: AppText.display(size: 24, color: AppColors.brand700)),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.ink50, borderRadius: BorderRadius.circular(16)),
          child: Text(
            '🗓️ Charged once. Added to the end of any time you have left.\n'
            '🔁 No automatic renewal - you choose when to pay again.',
            style: AppText.body(size: AppText.sm, color: AppColors.ink600, height: 1.6),
          ),
        ),
        const SizedBox(height: 16),
        if (busy)
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: AppColors.brand50, borderRadius: AppRadii.pillBorder),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const UiSpinner(size: 16),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      switch (state) {
                        CheckoutState.verifying => 'Confirming your payment…',
                        CheckoutState.paying => 'Finish paying in the Razorpay window',
                        _ => 'Opening secure payment…',
                      },
                      style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          UiButton(label: 'Pay ${rupees(total)} securely', size: UiButtonSize.lg, block: true, onPressed: _pay),
          const SizedBox(height: 4),
          UiButton(label: 'Cancel', variant: UiButtonVariant.ghost, block: true, onPressed: () => Navigator.of(context).pop()),
        ],
        const SizedBox(height: 8),
        Text(
          'Secured by Razorpay · UPI, cards & net banking',
          textAlign: TextAlign.center,
          style: AppText.body(size: AppText.xs, color: AppColors.ink400),
        ),
      ],
    );
  }
}

/// Where they are in the purchase: Review, Pay, Done.
class _Steps extends StatelessWidget {
  const _Steps({required this.current});
  final int current;

  static const _names = ['Review', 'Pay', 'Done'];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${current + 1} of 3: ${_names[current]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final (i, name) in _names.indexed) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: i <= current ? AppColors.brand600 : AppColors.ink200,
                ),
              ),
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < current ? AppColors.brand600 : (i == current ? AppColors.pink500 : AppColors.ink100),
              ),
              child: Text(
                i < current ? '✓' : '${i + 1}',
                style: AppText.body(
                  size: 12,
                  weight: FontWeight.w800,
                  color: i <= current ? AppColors.white : AppColors.ink400,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              name,
              style: AppText.body(
                size: 12,
                weight: FontWeight.w700,
                color: i == current ? AppColors.ink900 : AppColors.ink400,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
