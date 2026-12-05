import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// An icon-and-title heading for a block (`DashboardSection.vue`).
///
/// [icon] names artwork in `assets/icons/`; [emoji] in a coloured circle is
/// what shows without it.
class DashboardSection extends StatelessWidget {
  const DashboardSection({
    super.key,
    required this.emoji,
    required this.title,
    required this.child,
    this.icon,
    this.tone = AppColors.brand600,
    this.action,
  });

  final String emoji;
  final String title;
  final String? icon;
  final Color tone;
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final circle = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
      child: Emoji(emoji, size: 18),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            icon != null ? UiIcon(icon!, size: 36, fallback: circle) : ExcludeSemantics(child: circle),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: AppText.display(size: AppText.lg, color: AppColors.ink900)),
              ),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}
