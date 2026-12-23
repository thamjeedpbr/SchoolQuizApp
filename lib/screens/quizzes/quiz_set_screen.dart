import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/features.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/quiz/special_day.dart';
import '../../widgets/shared.dart';
import '../../widgets/subscription/subscription_required_prompt.dart';
import '../../widgets/ui/ui.dart';

/// The set, before the questions: what it is, and what to read or watch
/// (`pages/app/quizzes/[id].vue`). A separate screen from the answering, so a
/// comprehension passage gets the whole width and no timer.
class QuizSetScreen extends StatefulWidget {
  const QuizSetScreen({super.key, required this.id});
  final int id;

  @override
  State<QuizSetScreen> createState() => _QuizSetScreenState();
}

class _QuizSetScreenState extends State<QuizSetScreen> {
  QuestionGroupDetail? _group;
  bool _loading = true;
  String? _error;

  /// Ended, or not for this child's class or medium: a notification can outlive
  /// its set.
  bool _gone = false;

  /// SUBSCRIPTION_REQUIRED: a lapsed account. The plans popup is already up.
  bool _needsPlan = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    try {
      final data = asMap(await api.get('question-groups/${widget.id}?sets=1'));
      if (!mounted) return;
      setState(() {
        _group = data == null ? null : QuestionGroupDetail.fromJson(data);
        _error = null;
        _needsPlan = false;
        _gone = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'FEATURE_LOCKED' && e.feature != null) {
        context.pushReplacement(Features.unlockPath(e.feature!));
        return;
      }
      if (e.code == 'SUBSCRIPTION_REQUIRED') {
        setState(() => _needsPlan = true);
        return;
      }
      if (e.status == 404) {
        setState(() => _gone = true);
        return;
      }
      setState(() => _error = 'We could not open this set. Please try again.');
    } catch (_) {
      if (mounted) setState(() => _error = 'We could not open this set. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The answering screen, then a fresh count when the child comes back.
  Future<void> _start(int id) async {
    await context.push('/app/play?group_id=$id');
    if (mounted) _load();
  }

  String get _headerEmoji => switch (_group?.type) {
        'read_and_answer' => '📖',
        'watch_and_answer' => '🎬',
        // A plain set is a "Special day" set everywhere it is listed.
        _ => '🎉',
      };

  @override
  Widget build(BuildContext context) {
    final group = _group;
    const gap = SizedBox(height: 20);

    return AppPage(
      onRefresh: _load,
      children: [
        AppPageHeader(back: true, title: group?.name ?? 'Set', emoji: _headerEmoji),
        if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), gap],
        if (_gone)
          UiCard(
            child: UiEmptyState(
              emoji: '🎈',
              title: 'This set is not available any more',
              description: 'There are more quizzes waiting for you.',
              child: UiButton(label: 'See all quizzes', onPressed: () => openPath(context, '/app/quizzes')),
            ),
          ),
        if (_needsPlan) ...[
          UiCard(
            child: UiEmptyState(
              emoji: '🎟️',
              title: 'Subscribe to keep playing',
              description: 'Without a plan you get one Daily Quiz a day. A plan opens every set like this one.',
              child: UiButton(label: 'See plans', onPressed: () => openPath(context, subscriptionPath)),
            ),
          ),
          gap,
        ],
        if (_loading && group == null) ...[
          const UiSkeleton(height: 32),
          gap,
          const UiSkeleton(height: 224, radius: AppRadii.card),
        ] else if (group != null) ...[
          if ((group.description ?? '').isNotEmpty) ...[
            Text(group.description!, style: AppText.body(size: AppText.base, color: AppColors.ink600)),
            gap,
          ],
          if (group.report != null)
            SpecialDayView(group: group, onPlay: () => _start(group.id))
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: AppColors.brand100, borderRadius: AppRadii.pillBorder),
                child: Text(
                  '${group.progress.answered} / ${group.progress.total} answered',
                  style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.brand700),
                ),
              ),
            ),
            gap,
            QuizGroupContent(group: group),
            gap,
            // Nothing left: a finish line, not an error.
            if (group.questions.isEmpty)
              UiEmptyState(
                emoji: '🏁',
                title: 'You have finished this set',
                description: 'Every question here is done. They will not be asked again — the ones you got wrong '
                    'come back in your ordinary practice when they are due.',
                child: UiButton(label: 'Back to home', onPressed: () => context.go('/app')),
              )
            else
              UiButton(
                label: group.progress.answered > 0 ? 'Carry on' : 'Start the questions',
                size: UiButtonSize.lg,
                block: true,
                onPressed: () => _start(group.id),
              ),
          ],
        ],
      ],
    );
  }
}
