// Ports of QuizVerdict.vue, QuizFlashVerdict.vue and QuizCelebration.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// The "you got it" / "not quite" panel shown after an answer.
///
/// Wrong answers are never scolded: "Not quite", then the explanation, because
/// the point of getting one wrong here is that the question comes back later.
class QuizVerdict extends StatelessWidget {
  const QuizVerdict({
    super.key,
    required this.isCorrect,
    this.explanation,
    this.points,
    this.attempt,
    this.scored = true,
    this.streak,
    this.child,
  });

  final bool isCorrect;
  final String? explanation;
  final int? points;

  /// 1 for a first try, 2 for a second… only shown when it is not the first.
  final int? attempt;

  /// False once the daily scoring cap is reached.
  final bool scored;
  final int? streak;
  final Widget? child;

  static String _ordinal(int n) => '$n${n == 2 ? 'nd' : n == 3 ? 'rd' : 'th'}';

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;
    final a = attempt;

    return PopIn(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(wide ? 20 : 16),
          decoration: BoxDecoration(
            color: isCorrect ? AppColors.correct50 : AppColors.wrong50,
            borderRadius: AppRadii.cardBorder,
            border: Border.all(color: isCorrect ? AppColors.correct200 : AppColors.wrong200, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Emoji(isCorrect ? '🎉' : '💡', size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCorrect ? 'Correct!' : 'Not quite',
                          style: AppText.display(
                            size: AppText.lg,
                            color: isCorrect ? AppColors.correct700 : AppColors.wrong700,
                          ),
                        ),
                        if (isCorrect && (points ?? 0) > 0)
                          Text(
                            '+$points points${a != null && a > 1 ? ' · ${_ordinal(a)} try' : ''}',
                            style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.correct600),
                          )
                        else if (!isCorrect)
                          Text(
                            'You will see this one again later.',
                            style: AppText.body(size: AppText.sm, color: AppColors.wrong600),
                          ),
                      ],
                    ),
                  ),
                  if (isCorrect && (streak ?? 0) > 1) UiChip('🔥 $streak', tone: UiTone.accent),
                ],
              ),
              if (explanation != null && explanation!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  explanation!,
                  style: AppText.body(size: AppText.base, color: AppColors.ink700, height: 1.625),
                ),
              ],
              if (isCorrect && !scored) ...[
                const SizedBox(height: 12),
                Text(
                  "You have hit today's points limit - this still counts towards learning, just not the leaderboard.",
                  style: AppText.body(size: AppText.xs, color: AppColors.ink500),
                ),
              ],
              if (child != null) ...[const SizedBox(height: 16), child!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Right or wrong, and nothing else - the verdict for a timed run, where there
/// is no time to read an explanation before the screen moves on.
class QuizFlashVerdict extends StatelessWidget {
  const QuizFlashVerdict({super.key, required this.isCorrect, required this.points});
  final bool isCorrect;
  final int points;

  @override
  Widget build(BuildContext context) {
    final strong = isCorrect ? AppColors.correct700 : AppColors.wrong700;

    return PopIn(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isCorrect ? AppColors.correct50 : AppColors.wrong50,
            borderRadius: AppRadii.cardBorder,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCorrect ? AppColors.correct500 : AppColors.wrong500,
                  ),
                  child: Text(
                    isCorrect ? '✓' : '✕',
                    style: AppText.body(size: AppText.xl2, weight: FontWeight.w700, color: AppColors.white, height: 1),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isCorrect ? 'Correct!' : 'Not this time', style: AppText.display(size: AppText.lg, color: strong)),
                    Text(
                      isCorrect && points > 0 ? '+$points points' : 'Next question coming up…',
                      style: AppText.body(
                        size: AppText.sm,
                        weight: FontWeight.w700,
                        color: strong.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Level-ups and new badges, inline under the verdict. Renders nothing when
/// there is nothing to celebrate.
class QuizCelebration extends StatelessWidget {
  const QuizCelebration({super.key, required this.levelUp, required this.badges, this.topGap = 16});
  final bool levelUp;
  final List<EarnedBadge> badges;
  final double topGap;

  @override
  Widget build(BuildContext context) {
    if (!levelUp && badges.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(top: topGap),
      child: PopIn(
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accent300.withValues(alpha: 0.2),
              borderRadius: AppRadii.cardBorder,
              border: Border.all(color: AppColors.accent300, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (levelUp)
                  Row(
                    children: [
                      const Emoji('🎊', size: 18),
                      const SizedBox(width: 8),
                      Text('Level up!', style: AppText.display(size: AppText.lg, color: AppColors.accent600)),
                    ],
                  ),
                if (badges.isNotEmpty) ...[
                  if (levelUp) const SizedBox(height: 8),
                  for (var i = 0; i < badges.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Row(
                      children: [
                        Emoji(
                          (badges[i].icon == null || badges[i].icon!.isEmpty || badges[i].icon!.length > 8)
                              ? '🏅'
                              : badges[i].icon!,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'New badge: ${badges[i].name}',
                                style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink800),
                              ),
                              if (badges[i].description != null && badges[i].description!.isNotEmpty)
                                Text(
                                  badges[i].description!,
                                  style: AppText.body(size: AppText.xs, color: AppColors.ink600),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
