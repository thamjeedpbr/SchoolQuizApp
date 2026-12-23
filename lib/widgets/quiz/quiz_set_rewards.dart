// Port of QuizSetRewards.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../reward/reward_badge_icon.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// What a set earned beyond points: the level it reached and the badges that
/// landed, shown together once the set is over.
///
/// Never under a single answer. A level-up or a badge announced mid-set made
/// the set feel finished halfway through; held until the summary, it is the
/// prize at the end of the set. Renders nothing when there is nothing to show.
class QuizSetRewards extends StatelessWidget {
  const QuizSetRewards({super.key, required this.level, required this.badges, this.topGap = 20});
  final LevelRef? level;
  final List<EarnedBadge> badges;
  final double topGap;

  static String _icon(EarnedBadge b) => (b.icon == null || b.icon!.isEmpty || b.icon!.length > 8) ? '🏅' : b.icon!;

  Widget _disc(Widget child, {bool ring = false}) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.white,
      shape: BoxShape.circle,
      border: ring ? Border.all(color: AppColors.accent400, width: 3) : null,
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final reached = level;
    if (reached == null && badges.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: PopIn(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.accent300.withValues(alpha: 0.2),
            borderRadius: AppRadii.cardBorder,
            border: Border.all(color: AppColors.accent300, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NEW THIS SET',
                style: AppText.body(size: AppText.xs, weight: FontWeight.w800, color: AppColors.ink600),
              ),
              if (reached != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    _disc(
                      Text(
                        '${reached.number}',
                        style: AppText.display(size: AppText.xl, color: AppColors.brand600),
                      ),
                      ring: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Level ${reached.number} reached!',
                            style: AppText.display(size: AppText.base, color: AppColors.brand700),
                          ),
                          if (reached.title != null && reached.title!.isNotEmpty)
                            Text(
                              reached.title!,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink600),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              for (final badge in badges) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    _disc(RewardBadgeIcon(url: badge.iconUrl, size: 28, emoji: Emoji(_icon(badge), size: 22))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'New badge: ${badge.name}',
                            style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink800),
                          ),
                          if (badge.description != null && badge.description!.isNotEmpty)
                            Text(
                              badge.description!,
                              style: AppText.body(size: AppText.xs, color: AppColors.ink600),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
