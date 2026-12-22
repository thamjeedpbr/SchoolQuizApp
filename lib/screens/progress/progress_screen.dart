import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/progress/progress_subject_row.dart';
import '../../widgets/shared.dart';
import '../../widgets/ui/ui.dart';
import '../../services/features.dart';

/// How this child is learning: questions tried, how many were right, the
/// accuracy, and the same for every subject with its marks and score - the port
/// of pages/app/progress.vue.
///
/// No ranks here and no streak: ranks have their own tab.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  ProgressSummary? _progress;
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
      final data = await api.get('me/progress');
      if (!mounted) return;

      setState(() {
        _progress = ProgressSummary.fromJson(asMap(data) ?? const {});
        _failed = false;
      });
    } catch (e) {
      // A plan that lapsed since the account was read: the plans page, not an error.
      if (mounted && Features.followLock(context, e)) return;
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
        // The level leads, inside the banner: points are what a child watches climb.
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
          _heading('My learning'),
          const SizedBox(height: 12),
          // Accuracy leads, with the two counts it is made of below it.
          UiCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Overall accuracy',
                        style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink800),
                      ),
                    ),
                    Text('${progress.accuracy.round()}%', style: AppText.display(size: 36, color: AppColors.brand700)),
                  ],
                ),
                const SizedBox(height: 8),
                UiProgressBar(value: progress.accuracy),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: UiStatTile(emoji: '📝', value: fmtNum(progress.answered), label: 'Questions tried'),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: UiStatTile(
                        icon: 'accuracy',
                        emoji: '🎯',
                        value: fmtNum(progress.correct),
                        label: 'Correct answers',
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: UiStatTile(
                        icon: 'points',
                        emoji: '⭐',
                        value: fmtNum(progress.pointsTotal),
                        label: 'Total score',
                      ),
                    ),
                  ],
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
                description: 'Answer a few questions and your subjects will appear, with your marks in each.',
                child: UiButton(label: 'Answer a question', onPressed: () => context.push('/app/play')),
              ),
            ),
        ],
      ],
    );
  }

  Widget _heading(String text) => Semantics(
        header: true,
        child: Text(text, style: AppText.display(size: 18, color: AppColors.ink900)),
      );
}

class _HeroLevel extends StatelessWidget {
  const _HeroLevel({required this.level});
  final LevelStanding level;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.white.withValues(alpha: 0.75);
    final toNext = level.pointsToNext;
    // The SPAN of this level, not `points_for_next` (the next level's threshold).
    final span = level.pointsIntoLevel + (toNext ?? 0);
    final percent = toNext == null
        ? 100.0
        : (span > 0 ? (level.pointsIntoLevel / span * 100).clamp(0, 100).toDouble() : 100.0);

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
              toNext != null ? '${fmtNum(level.pointsIntoLevel)} / ${fmtNum(span)} points' : 'Top level',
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
