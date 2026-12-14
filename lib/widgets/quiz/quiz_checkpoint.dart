// Port of QuizCheckpoint.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'quiz_set_rewards.dart';

/// The pause between sets: how the last five questions went, and a way to stop.
///
/// A full stop, not a toast - "Keep going" has to be a decision, so that "Take
/// a break" is one too. No green and no red: those mean a verdict on one
/// answer. Purple and the reward yellow carry it instead.
class QuizCheckpoint extends StatelessWidget {
  const QuizCheckpoint({
    super.key,
    required this.correct,
    required this.total,
    required this.points,
    required this.onContinue,
    required this.onBreak,
    this.answered,
    this.timedOut = false,
    this.secondsLeft,
    this.marks = const [],
    this.badges = const [],
    this.level,
  });

  /// Right answers in the set just finished.
  final int correct;

  /// How many questions the set holds - five.
  final int total;

  /// How many were actually answered. Fewer than [total] if the clock won.
  final int? answered;

  /// Points earned in THIS set.
  final int points;
  final bool timedOut;

  /// Seconds still on the clock. Null on an untimed run.
  final int? secondsLeft;

  /// Right or wrong for each answer, in order.
  final List<bool> marks;

  /// Badges earned during the set.
  final List<EarnedBadge> badges;

  /// The level reached during the set - its overlay plays over this card.
  final LevelRef? level;
  final VoidCallback onContinue;
  final VoidCallback onBreak;

  /// Praise that means something - "great job" on one out of five is
  /// flattery a ten-year-old spots immediately.
  (String, String) get _message {
    final count = answered ?? total;
    if (timedOut) {
      return (
        '⏰',
        count > 0 ? 'The minute ran out after $count of $total.' : 'The minute ran out before the first answer.',
      );
    }
    if (correct == total) return ('🏆', 'Every single one. Brilliant!');
    if (correct * 2 >= total) return ('🎉', 'Nicely done — keep it up!');
    if (correct > 0) return ('💪', 'Some tricky ones there. Keep going!');
    return ('🌱', 'A hard set. The next five will be easier to spot.');
  }

  String? get _spare {
    final s = secondsLeft;
    if (timedOut || s == null || s <= 0) return null;
    return s == 1 ? 'Finished with a second to spare.' : 'Finished with $s seconds to spare.';
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;
    final (emoji, line) = _message;
    final spare = _spare;

    return UiCard(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: wide ? 32 : 24),
        child: Column(
          children: [
            Emoji(emoji, size: 48),
            const SizedBox(height: 12),
            Text(
              timedOut ? "Time's up" : 'Set complete',
              style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink500),
            ),
            const SizedBox(height: 4),
            Text(
              '$correct out of $total',
              textAlign: TextAlign.center,
              style: AppText.display(size: wide ? AppText.xl4 : AppText.xl3, color: AppColors.brand600),
            ),
            if (marks.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Slots(marks: marks, total: total, correct: correct),
            ],
            const SizedBox(height: 12),
            Text(
              line,
              textAlign: TextAlign.center,
              style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink600),
            ),
            if (spare != null) ...[
              const SizedBox(height: 4),
              Text(spare, textAlign: TextAlign.center, style: AppText.body(size: AppText.sm, color: AppColors.ink500)),
            ],
            const SizedBox(height: 16),
            if (points > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: AppColors.accent400, borderRadius: AppRadii.pillBorder),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Emoji('⭐', size: 16),
                    const SizedBox(width: 6),
                    Text(
                      '+${fmtNum(points)} points this set',
                      style: AppText.display(size: AppText.sm, color: AppColors.ink900),
                    ),
                  ],
                ),
              )
            else
              Text(
                'No points this time — the next five are worth just as much.',
                textAlign: TextAlign.center,
                style: AppText.body(size: AppText.sm, color: AppColors.ink500),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: QuizSetRewards(level: level, badges: badges),
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                children: [
                  UiButton(label: 'Keep going', size: UiButtonSize.lg, block: true, onPressed: onContinue),
                  const SizedBox(height: 10),
                  UiButton(label: 'Take a break', variant: UiButtonVariant.secondary, block: true, onPressed: onBreak),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One slot per question in the set: a star for a right answer, a dot for a
/// wrong one, a dashed ring for one the clock took. Shape carries the meaning,
/// not colour - and no green or red.
class _Slots extends StatelessWidget {
  const _Slots({required this.marks, required this.total, required this.correct});
  final List<bool> marks;
  final int total;
  final int correct;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$correct right out of $total',
      excludeSemantics: true,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < total; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 350 + i * 90),
              curve: Curves.easeOutBack,
              builder: (context, t, child) => Transform.scale(scale: t, child: child),
              child: _slot(i < marks.length ? marks[i] : null),
            ),
        ],
      ),
    );
  }

  Widget _slot(bool? right) {
    final (bg, fg, text, border) = switch (right) {
      true => (AppColors.accent400, AppColors.ink900, '★', null),
      false => (AppColors.ink100, AppColors.ink500, '•', null),
      null => (Colors.transparent, AppColors.ink300, '', Border.all(color: AppColors.ink200, width: 2)),
    };
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: border),
      child: Text(text, style: AppText.body(size: AppText.base, weight: FontWeight.w800, color: fg)),
    );
  }
}
