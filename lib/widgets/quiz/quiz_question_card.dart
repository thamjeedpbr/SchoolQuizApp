// Port of QuizQuestionCard.vue.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// The frame every question sits in: chips along the top, the question text,
/// an optional picture, then whatever answer control the type calls for.
/// Knows nothing about answering - that arrives as [child].
///
/// Pops in on mount; key it by the question id to replay for each question.
class QuizQuestionCard extends StatelessWidget {
  const QuizQuestionCard({
    super.key,
    required this.body,
    required this.child,
    this.difficulty,
    this.subject,
    this.classLabel,
    this.exam,
    this.image,
    this.points,
    this.isNew = false,
    this.footer,
  });

  final String body;
  final String? difficulty;
  final String? subject;
  final String? classLabel;
  final String? exam;
  final String? image;
  final String? points;

  /// Recently added: right first time earns extra XP.
  final bool isNew;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;

    final difficultyTone = switch (difficulty) {
      'easy' => UiTone.correct,
      'medium' => UiTone.accent,
      'hard' => UiTone.wrong,
      _ => UiTone.neutral,
    };

    final chips = <Widget>[
      if (isNew) const UiChip('🆕 New · extra XP', tone: UiTone.brand),
      if (classLabel != null) UiChip(classLabel!, tone: UiTone.brand),
      if (subject != null) UiChip(subject!),
      if (exam != null) UiChip(exam!, tone: UiTone.accent),
      if (difficulty != null && difficulty!.isNotEmpty)
        UiChip('${difficulty![0].toUpperCase()}${difficulty!.substring(1)}', tone: difficultyTone),
      if (points != null) UiChip('⭐ $points', tone: UiTone.accent),
    ];

    return PopIn(
      child: UiCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (chips.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(spacing: 8, runSpacing: 8, children: chips),
              ),
            Semantics(
              header: true,
              child: Text(
                body,
                style: AppText.display(
                  size: wide ? AppText.xl2 : AppText.xl,
                  weight: FontWeight.w700,
                  color: AppColors.ink900,
                  height: 1.375,
                ),
              ),
            ),
            if (image != null && image!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 256),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.xl2),
                    child: CachedNetworkImage(
                      imageUrl: image!,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      placeholder: (_, _) => const SizedBox(height: 160, child: UiSkeleton(height: 160, radius: AppRadii.xl2)),
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            child,
            if (footer != null) ...[const SizedBox(height: 20), footer!],
          ],
        ),
      ),
    );
  }
}
