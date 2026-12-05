import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';

/// The three kinds of curated set, described once (`useGroupCategories.ts`).
///
/// A plain themed set is "Special day" - Onam, Independence Day, exam eve.
/// The other two say what they ask of you before the questions start.
class GroupCategory {
  const GroupCategory({
    required this.type,
    required this.feature,
    required this.icon,
    required this.emoji,
    required this.title,
    required this.blurb,
    required this.ring,
  });

  /// `quiz` | `read_and_answer` | `watch_and_answer`
  final String type;

  /// The plan feature that opens sets of this kind.
  final String feature;

  /// Artwork in `assets/icons/`; falls back to [emoji].
  final String icon;
  final String emoji;
  final String title;
  final String blurb;

  /// The icon circle's colour.
  final Color ring;
}

abstract final class GroupCategories {
  static const all = <GroupCategory>[
    GroupCategory(
      type: 'quiz',
      feature: Feature.groupQuiz,
      icon: 'group-quiz',
      emoji: '🎉',
      title: 'Special day',
      blurb: 'Sets put together for an occasion.',
      ring: AppColors.pink500,
    ),
    GroupCategory(
      type: 'read_and_answer',
      feature: Feature.readAndAnswer,
      icon: 'group-read_and_answer',
      emoji: '📖',
      title: 'Read & quiz',
      blurb: 'Read the passage, then answer questions about it.',
      ring: AppColors.brand500,
    ),
    GroupCategory(
      type: 'watch_and_answer',
      feature: Feature.watchAndAnswer,
      icon: 'group-watch_and_answer',
      emoji: '🎬',
      title: 'Watch & quiz',
      blurb: 'Watch the video, then answer questions about it.',
      ring: AppColors.info500,
    ),
  ];

  static GroupCategory? byType(String? type) => all.where((c) => c.type == type).firstOrNull;

  /// Where the tile for a category leads.
  static String pathFor(String type) => '/app/quizzes/type/$type';

  /// Featured first, otherwise the order an admin set.
  static List<QuestionGroup> order(List<QuestionGroup> groups) => [
        ...groups.where((g) => g.isFeatured),
        ...groups.where((g) => !g.isFeatured),
      ];
}
