import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'reward_badge_icon.dart';

/// One badge, earned or not - the port of RewardBadgeTile.vue.
///
/// Unearned badges show how far along they are - "72 / 100" - rather than being
/// greyed out with no explanation. A visible target is a reason to carry on.
///
/// The big score badges start behind a level: they wear a padlock and name both
/// things they need, the level and the score.
class RewardBadgeTile extends StatelessWidget {
  const RewardBadgeTile({super.key, required this.badge});
  final BadgeProgress badge;

  /// `grayscale` - luminance into every channel.
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final earned = badge.earned;
    final icon = RewardBadgeIcon(
      url: badge.iconUrl,
      size: 40,
      emoji: Text(badge.icon ?? '🏅', style: const TextStyle(fontSize: 36, height: 1.1)),
    );

    return Semantics(
      container: true,
      label: earned ? '${badge.name}, earned' : '${badge.name}, ${badge.progress} of ${badge.target}'
              '${badge.locked ? ', opens after level ${badge.afterLevel}' : ''}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: earned ? AppColors.accent300.withValues(alpha: 0.25) : AppColors.white,
            borderRadius: AppRadii.cardBorder,
            border: earned ? Border.all(color: AppColors.accent300, width: 2) : null,
            boxShadow: earned ? null : AppShadows.card,
          ),
          child: Column(
            children: [
              if (badge.locked) const Align(alignment: Alignment.centerRight, child: UiLockBadge(small: true)),
              earned ? icon : Opacity(opacity: 0.35, child: ColorFiltered(colorFilter: _grayscale, child: icon)),
              const SizedBox(height: 8),
              Text(
                badge.name,
                textAlign: TextAlign.center,
                style: AppText.display(size: 14, weight: FontWeight.w700, color: AppColors.ink900, height: 1.25),
              ),
              if (badge.description != null && badge.description!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  badge.description!,
                  textAlign: TextAlign.center,
                  style: AppText.body(size: AppText.sm, color: AppColors.ink500, height: 1.375),
                ),
              ],
              if (earned) ...[
                const SizedBox(height: 8),
                const UiChip('Earned', tone: UiTone.accent),
              ] else ...[
                const SizedBox(height: 10),
                UiProgressBar(value: badge.percent, small: true),
                const SizedBox(height: 4),
                Text(
                  '${fmtNum(badge.progress)} / ${fmtNum(badge.target)}',
                  style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                ),
                if (badge.locked) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Opens after Level ${badge.afterLevel}',
                    textAlign: TextAlign.center,
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.brand700),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
