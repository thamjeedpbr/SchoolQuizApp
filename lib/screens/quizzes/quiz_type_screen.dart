import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/play_closed.dart';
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

  /// The subject chip picked; null is "All". Sets with no subject are [_other].
  int? _subject;
  static const _other = 0;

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
    // How far through each set they are has moved.
    playClosed.addListener(_load);
  }

  @override
  void dispose() {
    playClosed.removeListener(_load);
    super.dispose();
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

  /// Subject-wise: chips for the subjects these sets actually cover, so none
  /// leads to nothing, "Other" last. "All" shows one section per subject.
  Widget _sets(List<QuestionGroup> mine) {
    final names = <int, String>{};
    for (final g in mine) {
      names.putIfAbsent(g.subjectName == null ? _other : g.subjectId ?? _other, () => g.subjectName ?? 'Other');
    }
    int subjectOf(QuestionGroup g) => g.subjectName == null ? _other : g.subjectId ?? _other;
    final ids = [...names.keys.where((id) => id != _other), if (names.containsKey(_other)) _other];

    final many = ids.length > 1;
    final selected = ids.contains(_subject) ? _subject : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (many) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip('All', null, selected),
                for (final id in ids) ...[const SizedBox(width: 8), _chip(names[id]!, id, selected)],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        for (final (n, id) in ids.where((id) => selected == null || id == selected).indexed) ...[
          if (n > 0) const SizedBox(height: 20),
          if (many) ...[
            Semantics(
              header: true,
              child: Text(
                names[id]!.toUpperCase(),
                style: AppText.body(size: AppText.sm, weight: FontWeight.w800, color: AppColors.ink500),
              ),
            ),
            const SizedBox(height: 12),
          ],
          for (final (i, group) in mine.where((g) => subjectOf(g) == id).indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            DashboardGroupCard(group: group),
          ],
        ],
      ],
    );
  }

  Widget _chip(String label, int? id, int? selected) {
    final active = id == selected;

    return Semantics(
      button: true,
      selected: active,
      child: Pressable(
        onTap: () => setState(() => _subject = id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: active ? AppColors.brand600 : AppColors.white,
            borderRadius: AppRadii.pillBorder,
            boxShadow: active ? null : AppShadows.card,
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: AppText.body(
                size: AppText.sm,
                weight: FontWeight.w700,
                color: active ? AppColors.white : AppColors.ink700,
              ),
            ),
          ),
        ),
      ),
    );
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
      body = _sets(mine);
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
