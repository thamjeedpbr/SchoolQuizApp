import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../services/latest_daily_quiz.dart';
import '../../theme/tokens.dart';
import '../ui/countdown.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// Where this child is in today's daily quiz (`useDailyStatus`), for the tiles
/// that lead to it: start it, finish it, or done with a clock to the next one.
/// The server decides; this only draws it.
///
/// [builder] gets a null quiz while loading and when the call failed - the tile
/// still opens the quiz, and the play screen has the real answer.
class DailyStatus extends StatefulWidget {
  const DailyStatus({super.key, required this.builder});
  final Widget Function(BuildContext context, DailyQuiz? quiz, bool unavailable) builder;

  @override
  State<DailyStatus> createState() => DailyStatusState();
}

class DailyStatusState extends State<DailyStatus> {
  DailyQuiz? _quiz;
  bool _unavailable = false;
  Timer? _retry;

  @override
  void initState() {
    super.initState();
    latestDailyQuiz.addListener(_played);
    unawaited(reload());
  }

  @override
  void dispose() {
    latestDailyQuiz.removeListener(_played);
    _retry?.cancel();
    super.dispose();
  }

  void _played() {
    final quiz = latestDailyQuiz.value;
    if (quiz != null && mounted) setState(() => _quiz = quiz);
  }

  Future<void> reload() async {
    final api = context.read<ApiClient>();
    try {
      final quiz = DailyQuiz.fromJson(asMap(await api.get('daily-quiz')) ?? const {});
      if (mounted) {
        setState(() {
          _quiz = quiz;
          _unavailable = false;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _unavailable = e.code == 'NO_DAILY_QUIZ');
    } catch (_) {
      // Left as it was: the tile still opens the quiz.
    }
  }

  /// Midnight on a screen left open. Asked again, less and less often, while
  /// the server says it is not tomorrow yet - a fast phone clock gets there early.
  Future<void> _openNextDay([int attempt = 0]) async {
    final finished = _quiz?.date;
    await reload();
    if (!mounted || _quiz?.date != finished) return;

    final seconds = attempt >= 5 ? 60 : 3 * (1 << attempt);
    _retry?.cancel();
    _retry = Timer(Duration(seconds: seconds), () => unawaited(_openNextDay(attempt + 1)));
  }

  @override
  Widget build(BuildContext context) {
    final quiz = _quiz;
    final child = widget.builder(context, quiz, _unavailable);
    if (quiz == null || !quiz.isComplete) return child;

    // Rebuilds the tile every second, only while there is a clock to show.
    return Countdown(
      key: ValueKey(quiz.nextQuizAt),
      endsAt: quiz.nextQuizAt,
      onEnded: () => unawaited(_openNextDay()),
      builder: (context, _) => widget.builder(context, quiz, _unavailable),
    );
  }
}

/// "05:20:11" until the next daily quiz, or null when today's is not done.
String? nextDailyQuizIn(DailyQuiz? quiz) {
  if (quiz == null || !quiz.isComplete) return null;
  final left = DateTime.tryParse(quiz.nextQuizAt)?.difference(DateTime.now());
  if (left == null || left.inSeconds <= 0) return null;
  return '${twoDigits(left.inHours)}:${twoDigits(left.inMinutes % 60)}:${twoDigits(left.inSeconds % 60)}';
}

/// Today's Daily Quiz, on the home screen (`DashboardDailyCard.vue`).
///
/// A card of its own: it is the one way to play that is open to every child,
/// paid or not, and the only one that can be finished. Done still opens the
/// quiz's own screen, with today's score beside the same clock.
class DashboardDailyCard extends StatelessWidget {
  const DashboardDailyCard({super.key, this.statusKey});

  /// For pull to refresh.
  final GlobalKey<DailyStatusState>? statusKey;

  @override
  Widget build(BuildContext context) => DailyStatus(
    key: statusKey,
    builder: (context, quiz, unavailable) {
      final started = quiz != null && quiz.answered > 0;
      final done = quiz?.isComplete ?? false;
      final nextIn = nextDailyQuizIn(quiz);
      final note = switch (quiz) {
        _ when unavailable => 'No quiz for your class today',
        null => 'New questions every day',
        final q when done => 'You got ${q.correct} of ${q.total} right today',
        final q when started => '${q.answered} of ${q.total} done - keep going!',
        final q => '${q.total} questions · ${fmtNum(q.pointsMultiplier)}× points',
      };

      return Semantics(
        button: true,
        label: 'Daily Quiz. $note.${done ? ' See when the next one opens.' : ''}',
        excludeSemantics: true,
        child: Pressable(
          onTap: () => openPath(context, '/app/play?daily=1'),
          // The one hero on the home screen: bigger than the cards around it,
          // with its button the full width. White, not purple - the banner
          // above it is purple, and two of those read as one thing twice.
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.cardBorder,
              border: Border.all(color: AppColors.pink200, width: 2),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const UiIcon('daily-quiz', size: 56, fallback: Emoji('📅', size: 40)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Daily Quiz', style: AppText.display(size: AppText.xl, color: AppColors.ink900)),
                          const SizedBox(height: 2),
                          Text(
                            note,
                            style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (nextIn != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.brand50,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Next quiz in',
                            style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink700),
                          ),
                        ),
                        Text(nextIn, style: AppText.display(size: AppText.lg, color: AppColors.brand700)),
                      ],
                    ),
                  ),
                ] else if (!unavailable) ...[
                  const SizedBox(height: 12),
                  Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.pink500, borderRadius: AppRadii.pillBorder),
                    child: Text(
                      done ? 'Open' : (started ? 'Continue' : 'Start'),
                      style: AppText.body(size: AppText.base, weight: FontWeight.w800, color: AppColors.white),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
