// `components/profile/ProfileChildHero.vue` - who the app is answering as, at
// the top of the profile: the child's face, name, the three facts that decide
// what they are asked, and the three numbers they are playing for. Flat
// brand-600, the same treatment as AppHeroHeader.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

class ProfileChildHero extends StatelessWidget {
  const ProfileChildHero({super.key, required this.student, required this.canSwitch, required this.onEdit});
  final Student student;
  final bool canSwitch;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = student;
    final white = AppColors.white;

    Widget chip(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: white.withValues(alpha: 0.2), borderRadius: AppRadii.pillBorder),
          child: Text(text, style: AppText.body(size: 11.2, weight: FontWeight.w700, color: white)),
        );

    Widget stat(String label, String value) => Column(
          children: [
            Text(label, style: AppText.body(size: 10.4, weight: FontWeight.w700, color: white.withValues(alpha: 0.75))),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(size: 18, color: white)),
          ],
        );

    final school = s.school?.nameEn ?? s.schoolNameOther;

    return Container(
      decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.lift),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(top: -48, right: -40, child: _bloom(160)),
          Positioned(bottom: -56, left: -32, child: _bloom(128)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    // The switcher IS the avatar on an account with more than one child.
                    canSwitch
                        ? const StudentSwitcher()
                        : UiAvatar(name: s.name, gender: s.gender, size: UiAvatarSize.lg),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Answering as',
                              style: AppText.body(size: 12, weight: FontWeight.w700, color: white.withValues(alpha: 0.7))),
                          Semantics(
                            header: true,
                            child: Text(
                              s.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(size: 20, color: white),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (s.grade != null) chip('Class ${s.grade!.number}'),
                              chip(s.mediumPreference == 'ml' ? 'Malayalam' : 'English'),
                              if (s.examCategory != null) chip(s.examCategory!.shortName ?? s.examCategory!.name),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (school != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Emoji('🏫', size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          school,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(size: 14, color: white.withValues(alpha: 0.8)),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(16)),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(child: stat('Points', fmtNum(s.progress.pointsTotal))),
                        VerticalDivider(width: 1, thickness: 1, color: white.withValues(alpha: 0.2)),
                        Expanded(child: stat('Day streak', '${s.progress.streakCurrent}')),
                        VerticalDivider(width: 1, thickness: 1, color: white.withValues(alpha: 0.2)),
                        Expanded(child: stat('Level', '${s.progress.level}')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                UiButton(
                  label: "Edit ${s.name}'s details",
                  variant: UiButtonVariant.white,
                  size: UiButtonSize.sm,
                  block: true,
                  onPressed: onEdit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bloom(double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: AppColors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
        ),
      );
}
