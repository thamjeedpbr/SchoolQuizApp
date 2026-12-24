// A special day, opened - `QuizSpecialDay.vue` and `QuizSetDone.vue`.
//
// How far you are, the sets of five, the certificate and the day's own
// leaderboard, all on one page, with one thing to tap at the top. Every number
// is the server's (`?sets=1`), including whether the certificate is earned.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../models/topper.dart';
import '../../services/features.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../dashboard/topper_certificate.dart';
import '../leaderboard/leaderboard_widgets.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'quiz_set_rewards.dart';

/// Every question attended is all it takes; the certificate says how it went.
void showCompletionCertificate(BuildContext context, QuestionGroupDetail group) {
  final student = context.read<AuthStore>().student;
  final report = group.report;
  if (report == null) return;

  showTopperCertificate(
    context,
    name: student?.name ?? '',
    titles: const [],
    completion: DayCompletion(
      name: group.name,
      correct: report.correct,
      total: report.total,
      completedAt: DateTime.tryParse(group.certificate?.completedAt ?? ''),
    ),
    school: student?.school?.nameEn ?? student?.schoolNameOther,
    gender: student?.gender,
    exam: student?.examCategory?.code,
  );
}

class SpecialDayView extends StatefulWidget {
  const SpecialDayView({super.key, required this.group, required this.onPlay});

  /// Must carry a [QuestionGroupDetail.report].
  final QuestionGroupDetail group;
  final VoidCallback onPlay;

  @override
  State<SpecialDayView> createState() => _SpecialDayViewState();
}

class _SpecialDayViewState extends State<SpecialDayView> {
  GroupLeaderboard? _board;
  bool _boardFailed = false;

  @override
  void initState() {
    super.initState();
    _loadBoard();
  }

  /// A new [QuestionGroupDetail] means the page was fetched again - back from
  /// playing, or pulled to refresh - so their place may have moved.
  @override
  void didUpdateWidget(SpecialDayView old) {
    super.didUpdateWidget(old);
    if (!identical(old.group, widget.group)) _loadBoard();
  }

  Future<void> _loadBoard() async {
    if (!context.read<Features>().has(Feature.leaderboards)) return;
    try {
      final data = asMap(await context.read<ApiClient>().get('question-groups/${widget.group.id}/leaderboard'));
      if (!mounted) return;
      setState(() {
        _board = GroupLeaderboard.fromJson(data ?? const {});
        _boardFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _boardFailed = _board == null);
    }
  }

  static Widget _heading(String text) =>
      Text(text, style: AppText.display(size: AppText.lg, weight: FontWeight.w800, color: AppColors.ink900));

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 20);
    final certificate = widget.group.certificate;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hero(),
        gap,
        _report(),
        gap,
        _sets(),
        if (certificate != null && certificate.enabled) ...[gap, _certificate(certificate)],
        if (context.watch<Features>().has(Feature.leaderboards)) ...[gap, _leaderboard()],
      ],
    );
  }

  Widget _hero() {
    final group = widget.group;
    final r = group.report!;
    final board = _board;
    final soft = AppText.body(
      size: AppText.sm,
      weight: FontWeight.w600,
      color: AppColors.white.withValues(alpha: 0.85),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: CustomPaint(
                  painter: _RingPainter(r.percent / 100),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${r.percent}%', style: AppText.display(size: AppText.xl2, color: AppColors.white)),
                      Text('done', style: AppText.body(size: AppText.xs, weight: FontWeight.w600, color: AppColors.white)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.complete
                          ? 'You finished it all!'
                          : r.attended > 0
                          ? 'Keep going!'
                          : 'Ready to start?',
                      style: AppText.display(size: AppText.xl, color: AppColors.white),
                    ),
                    const SizedBox(height: 4),
                    Text('${r.attended} of ${r.total} questions answered', style: soft),
                    if (!r.complete)
                      Text('${r.pending} ${r.pending == 1 ? 'question' : 'questions'} left', style: soft),
                    if (board?.myRank != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.15),
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          '${ordinal(board!.myRank!)} of ${board.outOf} on the leaderboard',
                          style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (group.currentSet != null) ...[
            const SizedBox(height: 20),
            UiButton(
              label: '${r.attended > 0 ? 'Carry on' : 'Start'} · Set ${group.currentSet}',
              size: UiButtonSize.lg,
              block: true,
              onPressed: widget.onPlay,
            ),
          ] else ...[
            if (group.certificate?.earned ?? false) ...[
              const SizedBox(height: 20),
              UiButton(
                label: 'Get my certificate',
                size: UiButtonSize.lg,
                block: true,
                onPressed: () => showCompletionCertificate(context, group),
              ),
            ],
            if (group.questions.isNotEmpty) ...[
              const SizedBox(height: 12),
              UiButton(
                label: 'Try the ones you missed',
                variant: UiButtonVariant.white,
                block: true,
                onPressed: widget.onPlay,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _report() {
    final r = widget.group.report!;

    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('My report'),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: UiStatTile(emoji: '✅', value: '${r.correct}', label: 'Right')),
              Expanded(child: UiStatTile(emoji: '❌', value: '${r.wrong}', label: 'Wrong')),
              Expanded(child: UiStatTile(emoji: '⏳', value: '${r.pending}', label: 'Still to do')),
              Expanded(child: UiStatTile(emoji: '⭐', value: fmtNum(r.points), label: 'Points')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sets() => UiCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Question sets'),
        for (final set in widget.group.sets) ...[const SizedBox(height: 10), _setRow(set)],
      ],
    ),
  );

  Widget _setRow(GroupSet set) {
    final current = set.status == 'current';
    final done = set.status == 'done';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: current
            ? AppColors.white
            : done
            ? AppColors.brand50
            : AppColors.ink100.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadii.xl2),
        border: Border.all(color: current ? AppColors.pink500 : Colors.transparent, width: 2),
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
                color: current
                    ? AppColors.pink500
                    : done
                    ? AppColors.accent400
                    : AppColors.ink200,
              ),
              child: !current && !done
                  ? const Emoji('🔒', size: 18)
                  : Text(
                      done ? '✓' : '${set.number}',
                      style: AppText.display(size: AppText.lg, color: done ? AppColors.ink900 : AppColors.white),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set ${set.number}',
                  style: AppText.body(
                    size: AppText.base,
                    weight: FontWeight.w700,
                    color: current || done ? AppColors.ink900 : AppColors.ink500,
                  ),
                ),
                Text(
                  done
                      ? '${set.correct} of ${set.total} right · ${set.points} points'
                      : current
                      ? '${set.attended} of ${set.total} answered'
                      : 'Finish set ${set.number - 1} to open',
                  style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                ),
                if (current && set.attended > 0) ...[
                  const SizedBox(height: 6),
                  UiProgressBar(value: set.attended, max: set.total, small: true),
                ],
              ],
            ),
          ),
          if (current) ...[const SizedBox(width: 12), UiButton(label: 'Play', onPressed: widget.onPlay)],
        ],
      ),
    );
  }

  Widget _certificate(GroupCertificate certificate) {
    final r = widget.group.report!;

    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Opacity(opacity: certificate.earned ? 1 : 0.4, child: const UiIcon('certificate', size: 56, fallback: Emoji('🏆', size: 40))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading('My certificate'),
                    Text(
                      certificate.earned
                          ? 'You answered every question. Well done!'
                          : 'Answer every question to get it. ${r.pending} to go!',
                      style: AppText.body(size: AppText.sm, color: AppColors.ink600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (certificate.earned)
            UiButton(
              label: 'Get my certificate',
              block: true,
              onPressed: () => showCompletionCertificate(context, widget.group),
            )
          else
            UiProgressBar(value: r.attended, max: r.total, tone: UiBarTone.accent),
        ],
      ),
    );
  }

  Widget _leaderboard() {
    final board = _board;

    return UiCard(
      padded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), child: _heading('Leaderboard')),
          if (_boardFailed)
            UiEmptyState(
              emoji: '📡',
              title: 'Could not load the leaderboard',
              child: UiButton(label: 'Try again', variant: UiButtonVariant.secondary, onPressed: _loadBoard),
            )
          else if (board == null)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: UiSkeleton(height: 192, radius: AppRadii.card),
            )
          else if (board.entries.isEmpty)
            const UiEmptyState(
              emoji: '🌅',
              title: 'Nobody has scored here yet',
              description: 'Answer a question right and you could be the first!',
            )
          else ...[
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.cardBorder),
              child: LeaderboardPodium(entries: board.entries.take(3).toList(), intro: kAlwaysCompleteAnimation),
            ),
            for (final entry in board.entries.skip(3)) LeaderboardRow(entry: entry),
            // Further down than the places listed: their own row closes the list.
            if (board.me != null) LeaderboardRow(entry: board.me!),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// The percentage as a gold ring on the purple.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.fraction);
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final rect = (Offset.zero & size).deflate(stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = AppColors.white.withValues(alpha: 0.2));
    if (fraction > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, paint..color = AppColors.accent400);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}

/// Five questions done: how they went, how much of the day is left, and the
/// next five one tap away.
class SpecialDaySetDone extends StatelessWidget {
  const SpecialDaySetDone({
    super.key,
    required this.group,
    required this.marks,
    required this.points,
    required this.level,
    required this.badges,
    required this.onNext,
    required this.onReport,
  });

  /// Fetched after the last answer, so it holds the next questions already.
  final QuestionGroupDetail group;
  final List<bool> marks;
  final int points;
  final LevelRef? level;
  final List<EarnedBadge> badges;
  final VoidCallback onNext;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final r = group.report!;
    final upNext = group.questions.length;
    final right = marks.where((m) => m).length;

    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Emoji(r.complete ? '🏆' : '🎉', size: 48)),
          const SizedBox(height: 12),
          Text(
            r.complete ? 'You answered every question!' : 'Set done!',
            textAlign: TextAlign.center,
            style: AppText.display(size: AppText.xl2),
          ),
          if (marks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'You got $right of ${marks.length} right and earned $points points.',
              textAlign: TextAlign.center,
              style: AppText.body(size: AppText.base, color: AppColors.ink600),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, mark) in marks.indexed)
                  Semantics(
                    label: 'Question ${i + 1}: ${mark ? 'right' : 'wrong'}',
                    excludeSemantics: true,
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: mark ? AppColors.correct600 : AppColors.wrong600,
                      ),
                      child: Text(
                        mark ? '✓' : '✕',
                        style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(AppRadii.xl2)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${r.attended} of ${r.total} answered',
                        style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink900),
                      ),
                    ),
                    Text(
                      '${r.percent}%',
                      style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink900),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                UiProgressBar(value: r.attended, max: r.total),
                if (!r.complete) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${r.pending} left${group.certificate?.enabled ?? false ? ' until your certificate' : ''}',
                    style: AppText.body(size: AppText.sm, color: AppColors.ink600),
                  ),
                ],
              ],
            ),
          ),
          QuizSetRewards(level: level, badges: badges),
          const SizedBox(height: 24),
          if (r.complete) ...[
            UiButton(
              label: group.certificate?.earned ?? false ? 'Get my certificate' : 'See my report',
              size: UiButtonSize.lg,
              block: true,
              onPressed: onReport,
            ),
            if (upNext > 0) ...[
              const SizedBox(height: 12),
              UiButton(
                label: 'Try the ones you missed',
                variant: UiButtonVariant.secondary,
                block: true,
                onPressed: onNext,
              ),
            ],
          ] else ...[
            UiButton(
              label: 'Next $upNext ${upNext == 1 ? 'question' : 'questions'}',
              size: UiButtonSize.lg,
              block: true,
              onPressed: onNext,
            ),
            const SizedBox(height: 12),
            UiButton(label: 'See my report', variant: UiButtonVariant.secondary, block: true, onPressed: onReport),
          ],
        ],
      ),
    );
  }
}
