// `components/profile/ProfileLinkTile.vue` - a big tappable row on the profile
// hub. Deliberately chunky: these moved out of the bottom bar, so they have to
// be unmissable once you are here.

import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../theme/tokens.dart';
import '../app/app_shell.dart';
import '../ui/ui.dart';

class ProfileLinkTile extends StatelessWidget {
  const ProfileLinkTile({
    super.key,
    required String this.to,
    this.icon,
    required this.emoji,
    required this.title,
    required this.description,
    this.badge,
  }) : onTap = null;

  /// The same tile, doing [onTap] instead of opening a path - for a caller
  /// that needs to know when the page it opens is closed.
  const ProfileLinkTile.action({
    super.key,
    required VoidCallback this.onTap,
    this.icon,
    required this.emoji,
    required this.title,
    required this.description,
    this.badge,
  }) : to = null;

  final String? to;
  final VoidCallback? onTap;

  /// Basename in `assets/icons/`. Omit for a tile with no artwork yet.
  final String? icon;
  final String emoji;
  final String title;
  final String description;

  /// A number worth seeing without opening the page.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: '$title. $description',
      excludeSemantics: true,
      child: UiCard(
        onTap: onTap ?? () => openPath(context, to!),
        child: Row(
          children: [
            icon != null ? UiIcon(icon!, size: 44, fallback: Emoji(emoji, size: 30)) : Emoji(emoji, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.display(size: 16, weight: FontWeight.w700, color: AppColors.ink900)),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: 14, color: AppColors.ink500),
                  ),
                ],
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 8), UiChip(badge!, tone: UiTone.brand)],
            const SizedBox(width: 8),
            const PathIcon('M9 5l7 7-7 7', size: 16, strokeWidth: 2.4, color: AppColors.ink400),
          ],
        ),
      ),
    );
  }
}
