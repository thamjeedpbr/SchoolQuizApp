import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../services/play_modes.dart';
import '../../theme/tokens.dart';
import '../quiz_pick/quiz_mode_card.dart';
import '../ui/ui.dart';
import 'common.dart';

/// "Start a Quiz" - three ways into the feed, in one panel under the banner
/// (`DashboardStartGrid.vue`). Tiles pressed close together rather than three
/// separate cards, so they read as one launcher. "View All" leads to the
/// Quizzes screen, which lists every way to play.
class DashboardStartGrid extends StatelessWidget {
  const DashboardStartGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final tiles = PlayModes.modes(['random', 'timed', 'photo']);

    return UiCard(
      padded: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                UiIcon(
                  'start-quiz',
                  size: 36,
                  fallback: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.brand600, shape: BoxShape.circle),
                    child: const Emoji('🎮', size: 16),
                  ),
                ),
                const SizedBox(width: 10),
                Semantics(
                  header: true,
                  child: Text('Start a Quiz', style: AppText.display(size: AppText.base, color: AppColors.ink900)),
                ),
                const Spacer(),
                Semantics(
                  link: true,
                  label: 'View All',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openPath(context, '/app/quizzes'),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View All',
                            style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.brand700),
                          ),
                          const SizedBox(width: 4),
                          const StrokeIcon(StrokeIcon.arrow, size: 16, color: AppColors.brand700, strokeWidth: 2.2),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            EqualRow(gap: 8, children: [for (final m in tiles) QuizModeCard(mode: m)]),
          ],
        ),
      ),
    );
  }
}
