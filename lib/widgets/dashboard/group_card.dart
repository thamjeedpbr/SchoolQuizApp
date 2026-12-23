import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/features.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'common.dart';

/// One curated set, as a tile (`DashboardGroupCard.vue`). A set with no icon
/// falls back to an emoji chosen from its type.
class DashboardGroupCard extends StatelessWidget {
  const DashboardGroupCard({super.key, required this.group});
  final QuestionGroup group;

  static const _fallback = {'quiz': '🎉', 'read_and_answer': '📖', 'watch_and_answer': '🎬'};

  // "Special day" rather than "Quiz": every set is a quiz.
  static const _label = {'quiz': 'Special day', 'read_and_answer': 'Read & quiz', 'watch_and_answer': 'Watch & quiz'};

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final locked = !features.has(group.feature);
    final emoji = _fallback[group.type] ?? '🎉';
    final label = _label[group.type] ?? 'Special day';
    final count = group.questionCount;
    final done = group.percent == 100 ? 'Done' : '${group.percent}%';
    final line = '$label · $count ${count == 1 ? 'question' : 'questions'}';

    return Semantics(
      button: true,
      label: locked ? '${group.name} - locked. Choose a plan to unlock it.' : '${group.name}. $line${group.attended > 0 ? ', $done' : ''}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openPath(context, locked ? Features.unlockPath(group.feature) : '/app/quizzes/${group.id}'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadii.cardBorder,
            border: Border.all(color: AppColors.ink100),
            boxShadow: AppShadows.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(AppRadii.xl2)),
                child: (group.iconUrl ?? '').isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: group.iconUrl!,
                        width: 48,
                        height: 48,
                        fit: BoxFit.contain,
                        errorWidget: (_, _, _) => Emoji(emoji, size: 24),
                      )
                    : Emoji(emoji, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.ink900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: AppText.xs, color: AppColors.ink500),
                    ),
                    // Only once started: an empty bar says "behind" to a child who has not begun.
                    if (group.attended > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: UiProgressBar(value: group.attended, max: group.playable, small: true)),
                          const SizedBox(width: 8),
                          Text(
                            done,
                            style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.brand700),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (locked)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const UiLockBadge(small: true),
                    const SizedBox(width: 6),
                    Text('Unlock', style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.pink600)),
                  ],
                )
              else
                const StrokeIcon(StrokeIcon.chevron, size: 20, color: AppColors.ink300),
            ],
          ),
        ),
      ),
    );
  }
}
