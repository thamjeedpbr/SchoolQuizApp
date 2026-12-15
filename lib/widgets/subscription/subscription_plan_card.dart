// `components/subscription/SubscriptionPlanCard.vue` - one plan and its
// cadences. The cheapest per month is marked "Best value", because the reason
// to commit for a year is that it costs less per month.
//
// In the store builds the cadences are not buy buttons ([onBuy] is null): the
// card shows them, and [footer] carries whatever the platform allows instead.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/features.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// Rupees per month for a cycle, so the cadences can be compared honestly.
String perMonth(int amount, int months) => '₹${fmtNum((amount / months / 100).round())}/month';

class SubscriptionPlanCard extends StatelessWidget {
  const SubscriptionPlanCard({
    super.key,
    required this.plan,
    this.current = false,
    this.busy = false,
    this.free = const [],
    this.unlock,
    this.onBuy,
    this.footer,
  });

  final Plan plan;
  final bool current;

  /// Disables every cadence while a checkout is open.
  final bool busy;

  /// What the free tier already has, so the card lists only what it adds.
  final List<String> free;

  /// The feature the child tapped to get here, marked on the card.
  final String? unlock;

  /// Tapping a cadence. Null = the cadences are information only.
  final ValueChanged<int>? onBuy;
  final Widget? footer;

  int? get _bestValueId {
    if (plan.prices.isEmpty) return null;
    final sorted = [...plan.prices]..sort((a, b) => (a.amount / a.months).compareTo(b.amount / b.months));
    return sorted.first.id;
  }

  @override
  Widget build(BuildContext context) {
    // Premium has its own line, so it is left out of the chips.
    final adds = plan.features.where((f) => f != Feature.premiumQuestions && !free.contains(f)).toList();
    final best = _bestValueId;
    final body = AppText.body(size: 14, color: AppColors.ink700);

    Widget line(String emoji, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [Emoji(emoji, size: 14), const SizedBox(width: 8), Expanded(child: Text(text, style: body))]),
        );

    return Container(
      foregroundDecoration: current
          ? BoxDecoration(borderRadius: AppRadii.cardBorder, border: Border.all(color: AppColors.brand400, width: 2))
          : null,
      child: UiCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(plan.name, style: AppText.display(size: 18, color: AppColors.ink900))),
                if (current) ...[const SizedBox(width: 8), const UiChip('Your plan', tone: UiTone.brand)],
              ],
            ),
            if (plan.description != null && plan.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(plan.description!, style: AppText.body(size: 14, color: AppColors.ink500)),
              ),
            const SizedBox(height: 6),
            line('👧', '${plan.includedStudents} ${plan.includedStudents == 1 ? 'student' : 'students'} included'),
            if (plan.includesPremium) line('⭐', 'Premium questions'),
            if (plan.extraStudentsAvailable) line('➕', 'Add more students any time'),
            if (adds.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                free.isNotEmpty ? 'Everything free, plus' : 'Includes',
                style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.ink500),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final f in adds) _featureChip(f)],
              ),
            ],
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.only(top: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
              child: Column(
                children: [
                  for (final (i, price) in plan.prices.indexed) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _PriceRow(
                      price: price,
                      best: price.id == best && plan.prices.length > 1,
                      onTap: onBuy == null || busy ? null : () => onBuy!(price.id),
                      dimmed: onBuy != null && busy,
                    ),
                  ],
                ],
              ),
            ),
            if (plan.extraStudentsAvailable && plan.prices.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Extra student from ${plan.prices.first.extraStudentDisplay} per cycle.',
                  style: AppText.body(size: 12, color: AppColors.ink500),
                ),
              ),
            if (footer != null) Padding(padding: const EdgeInsets.only(top: 12), child: footer!),
          ],
        ),
      ),
    );
  }

  Widget _featureChip(String feature) {
    final on = feature == unlock;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: on ? AppColors.pink500 : AppColors.brand100, borderRadius: AppRadii.pillBorder),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(on ? '🔓' : '✓',
                style: AppText.body(size: 12, weight: FontWeight.w700, color: on ? AppColors.white : AppColors.brand800)),
          ),
          const SizedBox(width: 4),
          Text(
            Features.label(feature),
            style: AppText.body(size: 12, weight: FontWeight.w700, color: on ? AppColors.white : AppColors.brand800),
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.price, required this.best, required this.onTap, required this.dimmed});
  final PlanPrice price;
  final bool best;
  final VoidCallback? onTap;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(price.periodLabel, style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink800)),
                if (price.months > 1)
                  Text(
                    perMonth(price.amount, price.months) +
                        (price.hasDiscount && price.savingsDisplay != null ? ' · save ${price.savingsDisplay}' : ''),
                    style: AppText.body(size: 12, color: AppColors.ink500),
                  ),
              ],
            ),
          ),
          if (best) ...[const UiChip('Best value', tone: UiTone.accent), const SizedBox(width: 8)],
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price.amountDisplay, style: AppText.display(size: 16, color: AppColors.brand700)),
              if (price.hasDiscount && price.baseAmountDisplay != null)
                Text(
                  price.baseAmountDisplay!,
                  style: AppText.body(size: 10.4, weight: FontWeight.w700, color: AppColors.ink400)
                      .copyWith(decoration: TextDecoration.lineThrough),
                ),
            ],
          ),
        ],
      ),
    );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.ink200, width: 2),
    );

    return Opacity(
      opacity: dimmed ? 0.6 : 1,
      child: Material(
        color: AppColors.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? row
            : InkWell(onTap: onTap, child: Semantics(button: true, child: row)),
      ),
    );
  }
}
