import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/catalog.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/dashboard/group_card.dart';
import '../../widgets/quiz_pick/group_categories.dart';
import '../../widgets/ui/ui.dart';

/// Every set of one kind - "Special day", "Read & quiz" or "Watch & quiz"
/// (`pages/app/quizzes/type/[type].vue`). Reached from the tiles on the
/// Quizzes screen.
class QuizTypeScreen extends StatefulWidget {
  const QuizTypeScreen({super.key, required this.type});
  final String type;

  @override
  State<QuizTypeScreen> createState() => _QuizTypeScreenState();
}

class _QuizTypeScreenState extends State<QuizTypeScreen> {
  List<QuestionGroup> _groups = const [];
  bool _loading = true;
  bool _failed = false;

  GroupCategory? get _category => GroupCategories.byType(widget.type);

  @override
  void initState() {
    super.initState();
    // An address nobody links to - a typed URL, or one left from a rename.
    if (_category == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/app/quizzes');
      });
      return;
    }
    _load();
  }

  Future<void> _load() async {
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
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = _category;
    final mine = category == null
        ? const <QuestionGroup>[]
        : GroupCategories.order(_groups.where((g) => g.type == category.type).toList());

    final Widget body;
    if (_failed) {
      body = const UiAlert('We could not load these just now. Please try again.', tone: UiAlertTone.warning);
    } else if (_loading) {
      body = Column(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            const UiSkeleton(height: 72, radius: AppRadii.card),
          ],
        ],
      );
    } else if (mine.isEmpty) {
      body = UiEmptyState(
        emoji: category?.emoji ?? '🧩',
        title: 'Coming soon',
        description: 'No ${category?.title.toLowerCase() ?? ''} sets are running for your class just now. '
            'New ones appear here when your teachers add them.',
        child: UiButton(label: 'Practise instead', onPressed: () => context.push('/app/play')),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < mine.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            DashboardGroupCard(group: mine[i]),
          ],
        ],
      );
    }

    return AppPage(
      onRefresh: category == null ? null : _load,
      children: [
        AppPageHeader(
          back: true,
          title: category?.title ?? 'Sets',
          emoji: category?.emoji ?? '🧩',
          subtitle: category?.blurb,
          action: UiButton(
            label: 'All quizzes',
            size: UiButtonSize.sm,
            variant: UiButtonVariant.ghost,
            onPressed: () => openPath(context, '/app/quizzes'),
          ),
        ),
        body,
      ],
    );
  }
}
