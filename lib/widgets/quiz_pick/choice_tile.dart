import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// One choice on a "pick, then start" screen - Practice and Timed share it, so
/// a picked subject looks the same on both.
///
/// A toggle, not a link. Picked is said twice, for a child who cannot tell the
/// colours apart: the pink edge and fill, and a tick in the corner.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.selected,
    required this.label,
    required this.onTap,
    required this.leading,
    this.minHeight = 104,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget leading;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              curve: Motion.standard,
              constraints: BoxConstraints(minHeight: minHeight),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? AppColors.pink50 : AppColors.white,
                borderRadius: AppRadii.cardBorder,
                border: Border.all(color: selected ? AppColors.pink500 : AppColors.white, width: 2),
                boxShadow: selected ? null : AppShadows.card,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  leading,
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink900, height: 1.2),
                  ),
                ],
              ),
            ),
            if (selected)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.pink500, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, size: 16, color: AppColors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The bar a "pick, then start" screen ends in: what was picked, in a line,
/// over one button that always says the same short thing.
///
/// The choice used to be written into the button, which made its label a
/// sentence that changed length with every tap.
class StartBar extends StatelessWidget {
  const StartBar({super.key, required this.summary, required this.label, required this.onPressed});

  /// "Malayalam · Match the pairs", or what a quiz with nothing picked is.
  final String summary;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink700),
            ),
          ),
          const SizedBox(height: 8),
          UiButton(label: label, size: UiButtonSize.lg, block: true, onPressed: onPressed),
        ],
      ),
    );
  }
}
