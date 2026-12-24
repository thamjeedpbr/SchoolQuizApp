import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/play_closed.dart';
import '../../services/catalog.dart';
import '../../services/features.dart';
import '../../services/play_modes.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/dashboard/common.dart';
import '../../widgets/dashboard/daily_card.dart';
import '../../widgets/dashboard/section.dart';
import '../../widgets/dashboard/subject_row.dart';
import '../../widgets/quiz_pick/group_categories.dart';
import '../../widgets/quiz_pick/quiz_mode_card.dart';
import '../../widgets/ui/ui.dart';

/// Every way to answer a question, on one screen (`pages/app/quizzes/index.vue`).
///
/// The ways to play first, which always work; then the three kinds of curated
/// set, each a tile with a count and its own page; then the subjects. Each part
/// degrades on its own - a failed set list leaves the rest standing.
class QuizzesScreen extends StatefulWidget {
  const QuizzesScreen({super.key});

  @override
  State<QuizzesScreen> createState() => _QuizzesScreenState();
}

class _QuizzesScreenState extends State<QuizzesScreen> {
  List<QuestionGroup> _groups = const [];
  List<Subject> _subjects = const [];
  bool _loadingGroups = true;
  bool _loadingSubjects = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    // How far through each set they are has moved.
    playClosed.addListener(_loadGroups);
  }

  @override
  void dispose() {
    playClosed.removeListener(_loadGroups);
    super.dispose();
  }

  Future<void> _load() => Future.wait([_loadGroups(), _loadSubjects()]);

  Future<void> _loadGroups() async {
    final catalog = context.read<Catalog>();
    try {
      final groups = await catalog.questionGroups();
      if (mounted) {
        setState(() {
          _groups = groups;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loadingGroups = false);
    }
  }

  Future<void> _loadSubjects() async {
    final catalog = context.read<Catalog>();
    List<Subject> subjects;
    try {
      subjects = await catalog.subjects();
    } catch (_) {
      subjects = const [];
    }
    if (mounted) {
      setState(() {
        _subjects = subjects;
        _loadingSubjects = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: _load,
      children: [
        const SizedBox(height: 8),
        const AppHeroHeader(title: 'Your Quiz Journey Starts Here'),
        const SizedBox(height: 24),

        // No heading: each tile already says what it is. Two by two on a phone.
        EqualGrid(
          columns: 2,
          gap: 10,
          children: [
            for (final mode in PlayModes.modes())
              if (mode.key == 'daily')
                DailyStatus(
                  builder: (context, quiz, _) => QuizModeCard(mode: mode, nextIn: nextDailyQuizIn(quiz)),
                )
              else
                QuizModeCard(mode: mode),
          ],
        ),

        if (_failed) ...[
          const SizedBox(height: 24),
          const UiAlert(
            'We could not load the quiz sets just now. Everything above still works.',
            tone: UiAlertTone.warning,
          ),
        ],

        const SizedBox(height: 24),
        // One line of three, always - a child should see that video sets exist
        // even in a week when there are none.
        if (_loadingGroups)
          const EqualRow(
            gap: 8,
            children: [
              UiSkeleton(height: 100, radius: AppRadii.card),
              UiSkeleton(height: 100, radius: AppRadii.card),
              UiSkeleton(height: 100, radius: AppRadii.card),
            ],
          )
        else
          EqualRow(
            gap: 8,
            children: [
              for (final category in GroupCategories.all)
                _CategoryTile(
                  category: category,
                  count: _groups.where((g) => g.type == category.type).length,
                ),
            ],
          ),

        const SizedBox(height: 24),
        // Last, deliberately: a subject is the narrowest way to start.
        DashboardSection(
          icon: 'subject-wise',
          emoji: '📗',
          title: 'Subject wise',
          child: DashboardSubjectRow(subjects: _subjects, loading: _loadingSubjects),
        ),
      ],
    );
  }
}

/// One kind of set, with a count. A tile with sets opens its own page; an
/// empty one says "Coming soon" and is not a link at all.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count});
  final GroupCategory category;
  final int count;

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final live = count > 0;
    final locked = live && !features.has(category.feature);
    final note = live ? '$count ${count == 1 ? 'set' : 'sets'}' : 'Coming soon';

    final tile = Stack(
      fit: StackFit.passthrough,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: BoxDecoration(
            color: live ? AppColors.white : AppColors.white.withValues(alpha: 0.6),
            borderRadius: AppRadii.cardBorder,
            boxShadow: live ? AppShadows.card : null,
          ),
          child: Column(
            children: [
              Opacity(
                opacity: live ? 1 : 0.45,
                child: UiIcon(
                  category.icon,
                  size: 44,
                  fallback: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: live ? category.ring : AppColors.ink200, shape: BoxShape.circle),
                    child: Emoji(category.emoji, size: 18),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                category.title,
                textAlign: TextAlign.center,
                style: AppText.body(
                  size: AppText.xs,
                  weight: FontWeight.w800,
                  color: live ? AppColors.ink900 : AppColors.ink400,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                note,
                textAlign: TextAlign.center,
                style: AppText.body(
                  size: AppText.xs,
                  weight: FontWeight.w700,
                  color: live ? AppColors.brand600 : AppColors.ink400,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
        if (locked) const Positioned(top: 6, right: 6, child: UiLockBadge(small: true)),
      ],
    );

    if (!live) {
      return Semantics(label: '${category.title}. $note', excludeSemantics: true, child: tile);
    }

    // Still opens the list when locked: a child can see what is inside before
    // being asked for a plan. Each set in it carries its own lock.
    return Semantics(
      button: true,
      label: '${category.title}. $note${locked ? '. Locked' : ''}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openPath(context, GroupCategories.pathFor(category.type)),
        child: tile,
      ),
    );
  }
}
