// Port of QuizCheckpoint.vue.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../services/features.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'quiz_set_rewards.dart';

/// One line of the summary: what an answer was on and what it earned.
class SetRow {
  const SetRow({required this.subjectId, required this.correct, required this.points});
  final int? subjectId;
  final bool correct;
  final int points;
}

/// The pause between sets: how the last five questions went, and a way to stop.
///
/// A full stop, not a toast - "Keep going" has to be a decision, so that "Take
/// a break" is one too. No green and no red: those mean a verdict on one
/// answer. Purple and the reward yellow carry it instead.
class QuizCheckpoint extends StatefulWidget {
  const QuizCheckpoint({
    super.key,
    required this.correct,
    required this.total,
    required this.points,
    required this.onContinue,
    required this.onBreak,
    required this.onRevise,
    this.answered,
    this.timedOut = false,
    this.secondsLeft,
    this.marks = const [],
    this.rows = const [],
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

  /// One line per answer: its subject and what it earned.
  final List<SetRow> rows;

  /// Badges earned during the set.
  final List<EarnedBadge> badges;

  /// The level reached during the set - its overlay plays over this card.
  final LevelRef? level;
  final VoidCallback onContinue;
  final VoidCallback onBreak;

  /// Opens Smart Revision, offered in place of a break after a hard set.
  final VoidCallback onRevise;

  @override
  State<QuizCheckpoint> createState() => _QuizCheckpointState();
}

class _QuizCheckpointState extends State<QuizCheckpoint> {
  /// Filled in after the card opens. Both are decoration - a failure leaves
  /// those lines off, never an error.
  LevelStanding? _standing;
  Map<int, String> _subjects = const {};

  Features get _features => Features(context.read<AuthStore>());

  @override
  void initState() {
    super.initState();
    _loadStanding();
    _loadSubjects();
  }

  Future<void> _loadStanding() async {
    // Behind the plan: not asked for when it would be refused.
    if (!_features.has(Feature.progressStats)) return;
    try {
      final data = asMap(await context.read<ApiClient>().get('me/progress', query: {'subjects': 0}));
      if (data == null) return;
      final standing = ProgressSummary.fromJson(data).level;
      if (mounted) setState(() => _standing = standing);
    } catch (_) {}
  }

  Future<void> _loadSubjects() async {
    try {
      final list = await context.read<Catalog>().subjects();
      if (mounted) setState(() => _subjects = {for (final s in list) s.id: s.name});
    } catch (_) {}
  }

  /// Praise that means something - "great job" on one out of five is
  /// flattery a ten-year-old spots immediately.
  String get _message {
    final count = widget.answered ?? widget.total;
    if (widget.timedOut) {
      return count > 0
          ? 'The minute ran out after $count of ${widget.total}.'
          : 'The minute ran out before the first answer.';
    }

    final short = widget.total - widget.correct;
    if (short == 0) return 'Every single one. Brilliant!';
    if (short == 1) return "Nicely done. One more and it's a full set.";
    if (widget.correct * 2 >= widget.total) return 'Nicely done — keep it up!';
    if (widget.correct > 0) return 'A tough set. The $short you missed come back soon.';
    return 'A hard set. These come back soon, and they get easier.';
  }

  String? get _spare {
    final s = widget.secondsLeft;
    if (widget.timedOut || s == null || s <= 0) return null;
    return s == 1 ? 'Finished with a second to spare.' : 'Finished with $s seconds to spare.';
  }

  @override
  Widget build(BuildContext context) {
    // With Smart Revision on the plan a miss is filed there by name; without
    // it, it still comes back on the review ladder.
    final revision = _features.has(Feature.review);
    final missed = widget.rows.where((r) => !r.correct).length;
    final offerRevision = revision && missed > 0 && widget.correct * 2 < (widget.answered ?? widget.total);

    return Entrance(
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.brand600,
          borderRadius: AppRadii.cardBorder,
          boxShadow: AppShadows.card,
        ),
        child: Column(
          children: [
            _stage(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: _sheet(revision: revision, offerRevision: offerRevision),
            ),
          ],
        ),
      ),
    );
  }

  /// The score told twice - as stars, which a six-year-old reads, and as a
  /// number, which a parent does.
  Widget _stage() {
    final spare = _spare;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        children: [
          Text(
            widget.timedOut ? "Time's up" : 'Set complete',
            style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.white.withValues(alpha: 0.8)),
          ),
          if (widget.marks.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Stars(marks: widget.marks, total: widget.total, correct: widget.correct),
          ],
          const SizedBox(height: 8),
          Text(
            '${widget.correct} of ${widget.total}',
            textAlign: TextAlign.center,
            style: AppText.display(size: AppText.xl4, color: AppColors.white),
          ),
          const SizedBox(height: 8),
          Text(
            _message,
            textAlign: TextAlign.center,
            style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.white.withValues(alpha: 0.9)),
          ),
          if (spare != null) ...[
            const SizedBox(height: 4),
            Text(
              spare,
              textAlign: TextAlign.center,
              style: AppText.body(size: AppText.sm, color: AppColors.white.withValues(alpha: 0.75)),
            ),
          ],
        ],
      ),
    );
  }

  /// What the set earned, then what each answer did.
  Widget _sheet({required bool revision, required bool offerRevision}) {
    final level = widget.level;
    final standing = _standing;

    return Column(
      children: [
        if (widget.points > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: AppColors.accent400, borderRadius: AppRadii.pillBorder),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Emoji('⭐', size: 14),
                const SizedBox(width: 6),
                Text(
                  '+${fmtNum(widget.points)} points',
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

        // A level reached is the headline; otherwise, how close the next one is.
        if (level != null)
          Padding(padding: const EdgeInsets.only(top: 16), child: _reached(level))
        else if (standing != null)
          Padding(padding: const EdgeInsets.only(top: 16), child: _progress(standing)),

        if (widget.badges.isNotEmpty) QuizSetRewards(level: null, badges: widget.badges, topGap: 12),

        if (widget.rows.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < widget.rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.brand50),
            _row(i, widget.rows[i], revision),
          ],
        ],

        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            children: [
              UiButton(label: 'Keep going', size: UiButtonSize.lg, block: true, onPressed: widget.onContinue),
              const SizedBox(height: 10),
              UiButton(
                label: offerRevision ? 'Revise my mistakes' : 'Take a break',
                variant: UiButtonVariant.secondary,
                block: true,
                onPressed: offerRevision ? widget.onRevise : widget.onBreak,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reached(LevelRef level) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.brand50, borderRadius: AppRadii.cardBorder),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.brand600, borderRadius: BorderRadius.circular(12)),
              child: Text('${level.number}', style: AppText.display(size: AppText.xl, color: AppColors.accent400)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You reached Level ${level.number}',
                    style: AppText.display(size: AppText.base, color: AppColors.brand700),
                  ),
                  if ((level.title ?? '').isNotEmpty)
                    Text(
                      level.title!,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink600),
                    ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _progress(LevelStanding standing) {
    // Over the span of this level, not the running total.
    final fraction = standing.span > 0 ? (standing.xpIntoLevel / standing.span).clamp(0.0, 1.0) : 1.0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.brand50, borderRadius: AppRadii.cardBorder),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Level ${standing.number}', style: AppText.display(size: AppText.sm, color: AppColors.brand700)),
              Text('${fmtNum(standing.xpToNext)} XP to go', style: AppText.body(size: AppText.sm, color: AppColors.ink500)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: AppRadii.pillBorder,
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              color: AppColors.brand600,
              backgroundColor: AppColors.brand100,
              semanticsLabel: 'Level ${standing.number} progress',
            ),
          ),
        ],
      ),
    );
  }

  /// A right answer is a gold star and its points; a missed one is filed for
  /// revision - a place it is going, not a verdict.
  Widget _row(int i, SetRow row, bool revision) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: row.correct ? AppColors.accent400 : AppColors.brand100,
                shape: BoxShape.circle,
              ),
              child: row.correct
                  ? const Icon(Icons.star_rounded, size: 16, color: AppColors.ink900)
                  : const Emoji('🧠', size: 12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _subjects[row.subjectId] ?? 'Question ${i + 1}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(size: AppText.base, weight: FontWeight.w600, color: AppColors.ink800),
            ),
          ),
          const SizedBox(width: 12),
          if (row.correct)
            Text(
              row.points > 0 ? '+${row.points}' : 'Right',
              style: AppText.display(size: AppText.sm, color: AppColors.accent600),
            )
          else
            Text(
              revision ? 'In Smart Revision' : 'Comes back later',
              style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.brand600),
            ),
        ],
      ),
    );
  }
}

/// One slot per question in the set: a gold star for a right answer, an outline
/// for a wrong one, a fainter outline for one the clock took. They sit on a
/// shallow arc, highest in the middle - something won, not a row of checkboxes.
class _Stars extends StatelessWidget {
  const _Stars({required this.marks, required this.total, required this.correct});
  final List<bool> marks;
  final int total;
  final int correct;

  double _lift(int i) {
    final mid = (total - 1) / 2;
    if (mid <= 0) return 0;
    final d = (i - mid).abs() / mid;
    return (18 * (1 - d * d)).roundToDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$correct right out of $total',
      excludeSemantics: true,
      child: SizedBox(
        height: 72,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < total; i++)
                Padding(
                  padding: EdgeInsets.only(left: 3, right: 3, bottom: _lift(i)),
                  child: Entrance(
                    style: EntranceStyle.slot,
                    delay: Duration(milliseconds: 120 + i * 110),
                    child: _star(i < marks.length ? marks[i] : null, 36 + _lift(i) / 18 * 14.4),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _star(bool? right, double size) => switch (right) {
        true => Icon(Icons.star_rounded, size: size, color: AppColors.accent400),
        false => Icon(Icons.star_outline_rounded, size: size, color: AppColors.white.withValues(alpha: 0.45)),
        null => Icon(Icons.star_outline_rounded, size: size, color: AppColors.white.withValues(alpha: 0.25)),
      };
}
