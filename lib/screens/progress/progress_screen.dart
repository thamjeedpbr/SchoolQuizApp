import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/progress/progress_subject_row.dart';
import '../../widgets/shared.dart';
import '../../widgets/ui/ui.dart';

/// How this child is doing: streak, accuracy, per-subject mastery, and where
/// they stand on each board - the port of pages/app/progress.vue.
///
/// Scopes the student is not part of come back absent and are shown as "Not on
/// this board" rather than hidden, so the boards they could join are visible.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

/// The boards listed, in this order. `grade` is deliberately absent: a class
/// rank moves when a classmate answers, not when this child does.
const _scopeLabels = <String, String>{
  'overall': 'Everyone',
  'school': 'My school',
  'sub_district': 'Sub-district',
  'district': 'District',
  'state': 'State',
  'subject': 'Subject',
};

class _ProgressScreenState extends State<ProgressScreen> {
  ProgressSummary? _progress;
  List<(String, RankStanding?)> _ranks = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    final api = context.read<ApiClient>();

    try {
      final results = await Future.wait<dynamic>([
        api.get('me/progress'),
        api.get('me/rank', query: {'period': RankPeriod.weekly}).then<dynamic>((v) => v, onError: (_) => null),
      ]);
      if (!mounted) return;

      final rankMap = asMap(results[1]);
      final ranks = rankMap == null ? null : MyRanks.fromJson(rankMap);

      setState(() {
        _progress = ProgressSummary.fromJson(asMap(results[0]) ?? const {});
        // Every scope, in a fixed order, including the ones this child is not
        // part of - a missing school board is a prompt, not a secret.
        _ranks = ranks == null ? const [] : [for (final s in _scopeLabels.keys) (s, ranks.ranks[s])];
        _failed = false;
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = context.watch<AuthStore>().student;
    final progress = _progress;

    return AppPage(
      onRefresh: () => _load(silent: true),
      children: [
        const SizedBox(height: 8),
        // The level leads, inside the banner: XP is what a child watches climb.
        AppHeroHeader(
          title: 'Your Progress',
          back: true,
          subtitle: student == null ? null : '${student.name} · Class ${student.grade?.number ?? '—'}',
          child: progress == null ? null : _HeroLevel(level: progress.level),
        ),
        const SizedBox(height: 24),
        if (_loading && progress == null) ...[
          const UiSkeleton(height: 112, radius: AppRadii.card),
          const SizedBox(height: 16),
          const UiSkeleton(height: 224, radius: AppRadii.card),
        ] else if (_failed)
          const UiAlert('We could not load your progress. Check your connection and try again.', tone: UiAlertTone.error)
        else if (progress != null) ...[
          // One row of four: Points stays above the fold of its own card.
          UiCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: UiStatTile(emoji: '🔥', value: '${progress.streakCurrent}', label: 'Day streak')),
                const SizedBox(width: 4),
                Expanded(
                  child: UiStatTile(
                    icon: 'accuracy',
                    emoji: '✅',
                    value: '${progress.accuracy.round()}%',
                    label: 'Accuracy',
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(child: UiStatTile(emoji: '📝', value: fmtNum(progress.answered), label: 'Answered')),
                const SizedBox(width: 4),
                Expanded(
                  child: UiStatTile(icon: 'points', emoji: '⭐', value: fmtNum(progress.pointsTotal), label: 'Points'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _heading('Subjects'),
          const SizedBox(height: 12),
          if (progress.subjects.isNotEmpty)
            UiCard(
              padded: false,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (var i = 0; i < progress.subjects.length; i++)
                    ProgressSubjectRow(
                      key: ValueKey(progress.subjects[i].subject.id),
                      row: progress.subjects[i],
                      last: i == progress.subjects.length - 1,
                    ),
                ],
              ),
            )
          else
            UiCard(
              child: UiEmptyState(
                emoji: '🌱',
                title: 'Nothing here yet',
                description: 'Answer a few questions and your subjects will appear, with how far you have got in each.',
                child: UiButton(label: 'Answer a question', onPressed: () => context.push('/app/play')),
              ),
            ),
          if (_ranks.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: _heading('Your rank this week')),
                const SizedBox(width: 12),
                UiButton(
                  label: 'See the boards',
                  variant: UiButtonVariant.secondary,
                  size: UiButtonSize.sm,
                  onPressed: () => openPath(context, '/app/leaderboards'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            UiCard(
              padded: false,
              child: Column(
                children: [
                  for (var i = 0; i < _ranks.length; i++) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.ink100),
                    _RankRow(label: _scopeLabels[_ranks[i].$1] ?? _ranks[i].$1, standing: _ranks[i].$2),
                  ],
                ],
              ),
            ),
            // The weekly board is rebuilt overnight - say so, or a child who
            // just answered ten questions wonders why nothing moved.
            const SizedBox(height: 8),
            const LeaderboardFreshnessNote(period: RankPeriod.weekly),
            const SizedBox(height: 8),
            Text(
              'Add your school on your profile to appear on the school, sub-district and district boards.',
              style: AppText.body(size: 12, color: AppColors.ink500),
            ),
          ],
        ],
      ],
    );
  }

  Widget _heading(String text) => Semantics(
        header: true,
        child: Text(text, style: AppText.display(size: 18, color: AppColors.ink900)),
      );
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.label, required this.standing});
  final String label;
  final RankStanding? standing;

  @override
  Widget build(BuildContext context) {
    final s = standing;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: AppText.body(size: 16, weight: FontWeight.w600, color: AppColors.ink700)),
          ),
          if (s != null)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '#${s.rank}', style: AppText.display(size: 18, color: AppColors.brand700)),
                  if (s.outOf != null) TextSpan(text: ' of ${fmtNum(s.outOf!)}'),
                ],
              ),
              style: AppText.body(size: 14, color: AppColors.ink500),
            )
          else
            // No school means no school board. Said plainly, not hidden.
            Text('Not on this board', style: AppText.body(size: 14, color: AppColors.ink400)),
        ],
      ),
    );
  }
}

class _HeroLevel extends StatelessWidget {
  const _HeroLevel({required this.level});
  final LevelStanding level;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.white.withValues(alpha: 0.75);
    final toNext = level.xpToNext;
    // The SPAN of this level, not `xp_for_next` (the next level's threshold).
    final span = level.xpIntoLevel + (toNext ?? 0);
    final percent = toNext == null
        ? 100.0
        : (span > 0 ? (level.xpIntoLevel / span * 100).clamp(0, 100).toDouble() : 100.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Level ${level.number}',
                  style: AppText.display(size: 16, color: AppColors.white),
                  children: [
                    if (level.title != null)
                      TextSpan(
                        text: ' · ${level.title}',
                        style: AppText.body(size: 14, weight: FontWeight.w700, color: muted),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              toNext != null ? '${fmtNum(level.xpIntoLevel)} / ${fmtNum(span)} XP' : 'Top level',
              style: AppText.body(size: 12, weight: FontWeight.w700, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        UiProgressBar(value: percent, tone: UiBarTone.white, track: AppColors.white.withValues(alpha: 0.25)),
      ],
    );
  }
}
