import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../router.dart';
import '../../services/features.dart';
import '../../services/play_modes.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// One way into the feed, as a tinted tile with its own Start pill
/// (`QuizModeCard.vue`). Shared by the home screen's "Start a Quiz" panel and
/// the Quizzes screen, so Timed Quiz is the same tile in both places.
///
/// The whole tile is the target; the pill inside is only a label. A locked
/// tile keeps its colour and picture and gains a padlock and an "Unlock" pill
/// that goes to the plans page.
///
/// Fills the height it is given, so a row of these (see `EqualRow`) keeps
/// every Start pill on one line.
class QuizModeCard extends StatelessWidget {
  const QuizModeCard({super.key, required this.mode});
  final PlayMode mode;

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final locked = !features.has(mode.feature);

    return Semantics(
      button: true,
      label: locked ? '${mode.title} - locked. Choose a plan to unlock it.' : '${mode.title}. ${mode.note}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openPath(context, locked ? Features.unlockPath(mode.feature) : mode.to),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: mode.surface, borderRadius: AppRadii.cardBorder),
              child: Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: Center(
                      child: UiIcon(mode.icon, size: 44, fallback: Emoji(mode.emoji, size: 30)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    mode.title,
                    textAlign: TextAlign.center,
                    style: AppText.display(size: 13.6, color: AppColors.ink900, height: 1.2),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mode.note,
                    textAlign: TextAlign.center,
                    style: AppText.body(size: 11.2, weight: FontWeight.w700, color: AppColors.ink500, height: 1.2),
                  ),
                  const Spacer(),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 36),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    decoration: BoxDecoration(
                      color: locked ? AppColors.pink500 : mode.buttonBg,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        locked ? 'Unlock' : 'Start Now',
                        maxLines: 1,
                        style: AppText.body(
                          size: AppText.xs,
                          weight: FontWeight.w700,
                          color: locked ? AppColors.white : mode.buttonFg,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (locked) const Positioned(top: 6, right: 6, child: UiLockBadge(small: true)),
          ],
        ),
      ),
    );
  }
}
