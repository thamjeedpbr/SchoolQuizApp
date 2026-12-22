// `components/subscription/SubscriptionCheckoutSheet.vue` - the last screen
// before the money: what is being bought, for how many children, and what it
// comes to. Only reachable on Android, where the app takes payment itself.
//
// Arithmetic in paise, formatted once at the end; nothing is re-priced beyond
// multiplying by a count the server validates again anyway.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// Paise to rupees, in the Indian grouping.
String rupees(int paise) => '₹${fmtNum((paise / 100).round())}';

/// Resolves with the number of extra children when Pay is tapped, or null.
Future<int?> showSubscriptionCheckoutSheet(
  BuildContext context, {
  required Plan plan,
  required PlanPrice price,
  required int children,
  String forWhom = '',
}) {
  return showUiSheet<int>(
    context,
    title: '${plan.name} · ${price.periodLabel}',
    builder: (_) => _CheckoutBody(plan: plan, price: price, children: children, forWhom: forWhom),
  );
}

class _CheckoutBody extends StatefulWidget {
  const _CheckoutBody({required this.plan, required this.price, required this.children, required this.forWhom});
  final Plan plan;
  final PlanPrice price;
  final int children;

  /// The child and category this pays for - "Adithya · LSS".
  final String forWhom;

  @override
  State<_CheckoutBody> createState() => _CheckoutBodyState();
}

class _CheckoutBodyState extends State<_CheckoutBody> {
  /// Pre-filled to cover the children they already have - a default, not a floor.
  /// Nothing to add when extra students are not sold.
  late int _extra =
      widget.plan.extraStudentsAvailable ? (widget.children - widget.plan.includedStudents).clamp(0, 20) : 0;

  void _step(int by) => setState(() => _extra = (_extra + by).clamp(0, 20));

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final price = widget.price;
    final covered = plan.includedStudents + _extra;
    final extrasPaise = price.extraStudentAmount * _extra;
    final total = price.amount + extrasPaise;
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
        if (widget.forWhom.isNotEmpty) ...[
          Text('For ${widget.forWhom}', style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700)),
          const SizedBox(height: 16),
        ],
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
                            '${plan.includedStudents} included · ${price.extraStudentDisplay} each per cycle',
                            style: AppText.body(size: 12, color: AppColors.ink500),
                          ),
                        ],
                      ),
                    ),
                    stepButton('−', 'One fewer extra student', _extra == 0 ? null : () => _step(-1)),
                    SizedBox(
                      width: 32,
                      child: Text('$_extra', textAlign: TextAlign.center, style: AppText.display(size: 18, color: AppColors.ink900)),
                    ),
                    stepButton('+', 'One more extra student', _extra == 20 ? null : () => _step(1)),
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
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.only(top: 8),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink200))),
          child: row(
            Text('Total', style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink900)),
            Text(rupees(total), style: AppText.display(size: 18, color: AppColors.brand700)),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Charged once for this cycle. It is added to the end of whatever time you have left.',
          style: AppText.body(size: 12, color: AppColors.ink500),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: UiButton(label: 'Pay ${rupees(total)}', block: true, onPressed: () => Navigator.of(context).pop(_extra)),
            ),
            const SizedBox(width: 12),
            UiButton(label: 'Cancel', variant: UiButtonVariant.ghost, onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ],
    );
  }
}
