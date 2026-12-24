// `components/subscription/SubscriptionCountdown.vue` - how long is left on the
// plan: days, hours, minutes and seconds, ticking towards `ends_at`, the moment
// the server itself stops honouring it.

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/countdown.dart';

class SubscriptionCountdown extends StatelessWidget {
  const SubscriptionCountdown({super.key, required this.endsAt, this.onEnded});
  final String endsAt;
  final VoidCallback? onEnded;

  @override
  Widget build(BuildContext context) {
    return Countdown(
      endsAt: endsAt,
      onEnded: onEnded,
      builder: (context, left) {
        final parts = [
          ('Days', '${left.inDays}'),
          ('Hours', twoDigits(left.inHours % 24)),
          ('Minutes', twoDigits(left.inMinutes % 60)),
          ('Seconds', twoDigits(left.inSeconds % 60)),
        ];

        return Semantics(
          label: 'Time left on your plan: ${left.inDays} days and ${left.inHours % 24} hours',
          excludeSemantics: true,
          child: Row(
            children: [
              for (final (i, (label, value)) in parts.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                    decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      children: [
                        Text(value, maxLines: 1, style: AppText.display(size: 24, color: AppColors.brand700)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label, style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.ink500)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
