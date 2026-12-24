import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../app/app_shell.dart';
import '../ui/ui.dart';

/// The picture beside a tutorial topic (`TutorialTopicIcon.vue`): the SAME one
/// the feature wears in the app, so a child can match what they read to what
/// they tap.
///
/// Artwork where the feature has some, its navigation glyph where that is what
/// stands for it, and otherwise the topic's emoji - so a topic added on the
/// server later still has a picture.
class TutorialTopicIcon extends StatelessWidget {
  const TutorialTopicIcon({super.key, required this.topicKey, required this.emoji});
  final String topicKey;
  final String emoji;

  static const artwork = {
    'answering': 'accuracy',
    'daily_quiz': 'daily-quiz',
    'random_quiz': 'random-quiz',
    'timed_quiz': 'timed-quiz',
    'rewards': 'rewards',
    'progress': 'progress',
    'ranks': 'rank',
    'smart_revision': 'smart-revision',
    'plan': 'plan',
    'journey': 'journey',
    'profile': 'profile',
  };

  static const nav = {
    'start': '/app',
    'more_quizzes': '/app/quizzes',
  };

  @override
  Widget build(BuildContext context) {
    final art = artwork[topicKey];
    if (art != null) return UiIcon(art, size: 44, fallback: Emoji(emoji, size: 24));

    final glyph = appNav.where((item) => item.to == nav[topicKey]).firstOrNull?.icon;

    return SizedBox.square(
      dimension: 44,
      child: Center(
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: glyph == null ? AppColors.brand100 : AppColors.brand600,
            shape: BoxShape.circle,
          ),
          child: glyph == null ? Emoji(emoji, size: 24) : PathIcon(glyph, size: 22, color: AppColors.white),
        ),
      ),
    );
  }
}
