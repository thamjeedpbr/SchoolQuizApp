import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/tokens.dart';

/// The ways to start the endless feed, described once (`usePlayModes()`).
///
/// Every surface is a 100-level tint or stronger: it has to be visible against
/// BOTH white and the lavender page, because these tiles are used on both.
class PlayMode {
  const PlayMode({
    required this.key,
    required this.feature,
    required this.to,
    required this.icon,
    required this.emoji,
    required this.title,
    required this.note,
    required this.surface,
    required this.buttonBg,
    required this.buttonFg,
  });

  /// `daily` | `random` | `timed` | `photo`
  final String key;
  final String feature;
  final String to;

  /// Basename of the artwork in `assets/icons/`.
  final String icon;
  final String emoji;
  final String title;
  final String note;
  final Color surface;
  final Color buttonBg;
  final Color buttonFg;
}

abstract final class PlayModes {
  static final all = <PlayMode>[
    const PlayMode(
      key: 'daily',
      feature: Feature.dailyQuiz,
      icon: 'daily-quiz',
      to: '/app/play?daily=1',
      emoji: '📅',
      title: 'Daily Quiz',
      note: '2× points today',
      surface: AppColors.brand100,
      buttonBg: AppColors.brand600,
      buttonFg: AppColors.white,
    ),
    const PlayMode(
      key: 'random',
      feature: Feature.randomQuiz,
      icon: 'random-quiz',
      to: '/app/play',
      emoji: '🎲',
      title: 'Random Quiz',
      note: 'A mix for you',
      surface: AppColors.pink100,
      buttonBg: AppColors.pink500,
      buttonFg: AppColors.white,
    ),
    PlayMode(
      key: 'timed',
      feature: Feature.timedQuiz,
      icon: 'timed-quiz',
      to: '/app/play?timed=1',
      emoji: '⏱️',
      title: 'Timed Quiz',
      note: '5 in a minute',
      surface: AppColors.accent300.withValues(alpha: 0.5),
      buttonBg: AppColors.accent400,
      buttonFg: AppColors.ink900,
    ),
    PlayMode(
      key: 'photo',
      feature: Feature.photoQuiz,
      icon: 'photo-quiz',
      to: '/app/play?type=image_identify',
      emoji: '🖼️',
      title: 'Photo Quiz',
      note: 'Identify the picture',
      surface: AppColors.info500.withValues(alpha: 0.15),
      buttonBg: AppColors.brand600,
      buttonFg: AppColors.white,
    ),
  ];

  /// `only` keeps the given keys, in the order asked for.
  static List<PlayMode> modes([List<String>? only]) {
    if (only == null) return all;
    return only.map((k) => all.where((m) => m.key == k).firstOrNull).whereType<PlayMode>().toList();
  }
}

/// The five quiz types, described once (`useQuizTypes()`).
class QuizTypeMeta {
  const QuizTypeMeta({
    required this.type,
    required this.title,
    required this.blurb,
    required this.note,
    required this.icon,
    required this.emoji,
    required this.color,
  });

  final String type;
  final String title;
  final String blurb;
  final String note;
  final String icon;
  final String emoji;
  final Color color;
}

abstract final class QuizTypes {
  static const all = <QuizTypeMeta>[
    QuizTypeMeta(
      type: QuestionType.mcq,
      icon: 'mcq-quiz',
      title: 'MCQ Quiz',
      blurb: 'Pick the right answer from four choices',
      note: 'Four choices',
      emoji: '📝',
      color: AppColors.quizMcq,
    ),
    QuizTypeMeta(
      type: QuestionType.imageIdentify,
      icon: 'photo-quiz',
      title: 'Photo Quiz',
      blurb: 'Look at the picture and name what you see',
      note: 'Name the picture',
      emoji: '🖼️',
      color: AppColors.quizPhoto,
    ),
    QuizTypeMeta(
      type: QuestionType.trueFalse,
      icon: 'true-false-quiz',
      title: 'True or False',
      blurb: 'Decide whether the statement is right',
      note: 'Right or wrong',
      emoji: '✅',
      color: AppColors.quizTrueFalse,
    ),
    QuizTypeMeta(
      type: QuestionType.match,
      icon: 'match-quiz',
      title: 'Match the Following',
      blurb: 'Join each item to its partner',
      note: 'Join the pairs',
      emoji: '🧩',
      color: AppColors.quizMatch,
    ),
    QuizTypeMeta(
      type: QuestionType.fillBlank,
      icon: 'fill-blank-quiz',
      title: 'Fill in the Blanks',
      blurb: 'Type the missing word',
      note: 'Type the word',
      emoji: '✏️',
      color: AppColors.quizBlank,
    ),
  ];

  static QuizTypeMeta? byType(String? type) => all.where((t) => t.type == type).firstOrNull;
}
