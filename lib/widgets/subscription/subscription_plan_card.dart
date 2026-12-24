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

/// The cadences are a radio group with one pink "Continue" under them: tapping
/// a price never charged anything, so it is a choice, and the button says what
/// it will open. The cheapest per month is pre-selected and marked.
class SubscriptionPlanCard extends StatefulWidget {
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

  /// Disables the card while a checkout is open.
  final bool busy;

  /// What the free tier already has, so the card lists only what it adds.
  final List<String> free;

  /// The feature the child tapped to get here, marked on the card.
  final String? unlock;

  /// "Continue" with the cadence picked. Null = the cadences are information only.
  final ValueChanged<int>? onBuy;
  final Widget? footer;

  @override
  State<SubscriptionPlanCard> createState() => _SubscriptionPlanCardState();
}

class _SubscriptionPlanCardState extends State<SubscriptionPlanCard> {
  /// Six fits a phone screen without pushing the prices below the fold.
  static const _fold = 6;
  bool _showAll = false;
  int? _picked;

  Plan get plan => widget.plan;

  int? get _bestValueId {
    if (plan.prices.length < 2) return null;
    final sorted = [...plan.prices]..sort((a, b) => (a.amount / a.months).compareTo(b.amount / b.months));
    return sorted.first.id;
  }

  PlanPrice? get _selected {
    final id = _picked ?? _bestValueId;
    return plan.prices.where((p) => p.id == id).firstOrNull ?? plan.prices.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    // Premium has its own line, so it is left out of the list. The one they
    // tapped goes first, so it is never hidden behind "+ more".
    var adds = plan.features.where((f) => f != Feature.premiumQuestions && !widget.free.contains(f)).toList();
    final unlock = widget.unlock;
    if (unlock != null && adds.contains(unlock)) adds = [unlock, ...adds.where((f) => f != unlock)];
    final visible = _showAll ? adds : adds.take(_fold).toList();

    final buying = widget.onBuy != null;
    final selected = _selected;
    final best = _bestValueId;
    final heading = AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.ink500);

    final ring = widget.current ? AppColors.brand400 : (unlock != null ? AppColors.pink200 : null);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.white, borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.card),
      foregroundDecoration: ring == null
          ? null
          : BoxDecoration(borderRadius: AppRadii.cardBorder, border: Border.all(color: ring, width: 2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (adds.isNotEmpty) ...[
                  Text(widget.free.isNotEmpty ? 'EVERYTHING FREE, PLUS' : 'INCLUDES', style: heading),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (_, box) => Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        for (final f in visible) SizedBox(width: (box.maxWidth - 12) / 2, child: _feature(f)),
                      ],
                    ),
                  ),
                  if (adds.length > _fold)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _showAll = !_showAll),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text(
                          _showAll ? 'Show less' : '+ ${adds.length - _fold} more',
                          style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand600),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
                if (plan.prices.isNotEmpty) ...[
                  Text(buying ? 'CHOOSE HOW LONG' : 'PRICES', style: heading),
                  const SizedBox(height: 14),
                  for (final (i, price) in plan.prices.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _PriceTile(
                      price: price,
                      best: price.id == best,
                      selected: buying && price.id == selected?.id,
                      radio: buying,
                      onTap: !buying || widget.busy ? null : () => setState(() => _picked = price.id),
                    ),
                  ],
                ],
                if (buying && selected != null) ...[
                  const SizedBox(height: 16),
                  UiButton(
                    label: '${widget.current ? 'Extend' : 'Continue'} · ${selected.amountDisplay}',
                    size: UiButtonSize.lg,
                    block: true,
                    disabled: widget.busy,
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => widget.onBuy!(selected.id),
                  ),
                  if (_savingsLine(selected) case final line?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        line,
                        textAlign: TextAlign.center,
                        style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                      ),
                    ),
                ],
                if (widget.footer != null) Padding(padding: const EdgeInsets.only(top: 12), child: widget.footer!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Extra students are not sold now (each child has their own plan): no price, no line.
  String? _savingsLine(PlanPrice price) {
    final parts = [
      if ((price.savingsDisplay ?? '').isNotEmpty) 'You save ${price.savingsDisplay}',
      if (plan.extraStudentsAvailable && price.extraStudentDisplay.isNotEmpty)
        'Extra student ${price.extraStudentDisplay} each',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// The plan's name on a soft lavender band, so each card has a clear top.
  Widget _header() {
    Widget pill(String emoji, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: AppColors.white, borderRadius: AppRadii.pillBorder, boxShadow: AppShadows.card),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Emoji(emoji, size: 12),
              const SizedBox(width: 6),
              Text(text, style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.brand800)),
            ],
          ),
        );

    return Container(
      color: AppColors.brand50,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(plan.name, style: AppText.display(size: 20, color: AppColors.ink900))),
              if (widget.current) ...[const SizedBox(width: 8), const UiChip('Your plan', tone: UiTone.brand)],
            ],
          ),
          if ((plan.description ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(plan.description!, style: AppText.body(size: 14, color: AppColors.ink500)),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              pill('👧', '${plan.includedStudents} ${plan.includedStudents == 1 ? 'student' : 'students'}'),
              if (plan.includesPremium) pill('⭐', 'Premium questions'),
              if (plan.extraStudentsAvailable) pill('➕', 'Add students any time'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _feature(String feature) {
    final on = feature == widget.unlock;

    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? AppColors.pink500 : AppColors.brand100, shape: BoxShape.circle),
            child: Text(
              on ? '🔓' : '✓',
              style: AppText.body(size: 11, weight: FontWeight.w800, color: on ? AppColors.white : AppColors.brand700),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            Features.label(feature),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(size: 14, weight: FontWeight.w600, color: on ? AppColors.pink700 : AppColors.ink700),
          ),
        ),
      ],
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({
    required this.price,
    required this.best,
    required this.selected,
    required this.radio,
    required this.onTap,
  });
  final PlanPrice price;
  final bool best;
  final bool selected;

  /// Draws the radio dot - only where a cadence can be chosen.
  final bool radio;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? AppColors.pink50 : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? AppColors.pink500 : AppColors.ink200, width: 2),
      ),
      child: Row(
        children: [
          if (radio) ...[
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? AppColors.pink500 : AppColors.ink300, width: 2),
              ),
              child: selected
                  ? Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(color: AppColors.pink500, shape: BoxShape.circle),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      price.periodLabel,
                      style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.ink900),
                    ),
                    if (price.hasDiscount && price.discountPercent > 0)
                      UiChip('${price.discountPercent}% off', tone: UiTone.accent),
                  ],
                ),
                if (price.months > 1)
                  Text(perMonth(price.amount, price.months), style: AppText.body(size: 12, color: AppColors.ink500)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price.amountDisplay, style: AppText.display(size: 18, color: AppColors.brand700)),
              if (price.hasDiscount && price.baseAmountDisplay != null)
                Text(
                  price.baseAmountDisplay!,
                  style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.ink400)
                      .copyWith(decoration: TextDecoration.lineThrough),
                ),
            ],
          ),
        ],
      ),
    );

    final tile = !best
        ? body
        : Stack(
            clipBehavior: Clip.none,
            fit: StackFit.passthrough,
            children: [
              body,
              // Sits on the tile's top border, like a ribbon.
              Positioned(
                top: -9,
                left: 40,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.pillBorder),
                  child: Text('BEST VALUE', style: AppText.body(size: AppText.xs, weight: FontWeight.w800, color: AppColors.white)),
                ),
              ),
            ],
          );

    if (onTap == null) return tile;

    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: tile),
    );
  }
}
