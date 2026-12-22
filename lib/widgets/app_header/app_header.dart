import 'package:material_ui/material_ui.dart';

import '../../models/topper.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../app/app_shell.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'greeting_mascot.dart';
import 'header_decor.dart';

/// The top of the home screen: the mark, the child, the bell (`AppHeader.vue`).
///
/// Light, not a purple banner - the logo's "LEARNING" is deep purple and would
/// vanish on one. Rounded at the bottom (`curve-bottom`), with the confetti
/// clipped by the curve. Runs up under the status bar.
///
/// [compact] drops the greeting line, the decoration and the character.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.name,
    this.subtitle,
    this.unread = 0,
    this.compact = false,
    this.gender,
    this.title,
    this.onCertificate,
  });

  final String name;
  final String? subtitle;
  final int unread;
  final bool compact;

  /// Chooses the greeting character. Null gets the house (boy) artwork.
  final String? gender;

  /// The child's best place on a live board, if they are in a top ten: the
  /// greeting becomes "Congratulations," with a button to that certificate.
  final TopperTitle? title;
  final VoidCallback? onCertificate;

  static const _bell = 'M18 8a6 6 0 1 0-12 0c0 5-2 6-2 6h16s-2-1-2-6M13.7 20a2 2 0 0 1-3.4 0';

  /// Greets by the device clock.
  static String greeting([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final side = MediaQuery.sizeOf(context).width >= 640 ? 24.0 : 16.0;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: ColoredBox(
        color: AppColors.white,
        child: Stack(
          children: [
            if (!compact) const Positioned.fill(child: AppHeaderDecor()),
            Padding(
              padding: EdgeInsets.fromLTRB(side, top + 16, side, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        label: 'Hywill Learning home',
                        button: true,
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: () => openPath(context, '/app'),
                          child: const UiLogo(withTagline: true, size: UiLogoSize.sm),
                        ),
                      ),
                      const Spacer(),
                      _Bell(unread: unread),
                      const SizedBox(width: 8),
                      const StudentSwitcher(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: AppGreeting(
                          name: name,
                          subtitle: compact ? null : subtitle,
                          title: compact ? null : title,
                          onCertificate: onCertificate,
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: 12),
                        Transform.translate(
                          offset: const Offset(0, 4),
                          child: AppGreetingMascot(gender: gender),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Good morning, Anu!" - or, for a child in the top ten of a board,
/// "Congratulations, Anu!" with what they won and a small button to that
/// certificate, where the tagline usually sits.
class AppGreeting extends StatelessWidget {
  const AppGreeting({super.key, required this.name, this.subtitle, this.title, this.onCertificate});

  final String name;
  final String? subtitle;
  final TopperTitle? title;
  final VoidCallback? onCertificate;

  @override
  Widget build(BuildContext context) {
    final won = title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (won != null) const TextSpan(text: '🎉 ', semanticsLabel: ''),
              TextSpan(text: won != null ? 'Congratulations,' : AppHeader.greeting()),
            ],
          ),
          style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink500),
        ),
        Semantics(
          header: true,
          child: Text('$name!', style: AppText.display(size: AppText.xl, color: AppColors.brand600)),
        ),
        if (won != null) ...[
          const SizedBox(height: 2),
          Text("You're ${won.inSentence}.", style: AppText.body(size: AppText.xs, color: AppColors.ink600)),
          const SizedBox(height: 8),
          // As wide as its words: a small button beside the character, not a bar.
          IntrinsicWidth(
            child: UiButton(
              label: 'Get your certificate',
              // A fixed box: an emoji font that loads late must not squeeze the words.
              icon: const SizedBox(width: 18, child: Center(child: Emoji('🏆', size: 14))),
              size: UiButtonSize.sm,
              onPressed: onCertificate,
            ),
          ),
        ] else if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text.rich(
              TextSpan(
                text: '$subtitle ',
                children: const [TextSpan(text: '⭐', semanticsLabel: '')],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(size: AppText.xs, color: AppColors.ink500),
            ),
          ),
      ],
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.unread});
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.94,
        onTap: () => openPath(context, '/app/notifications'),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(AppRadii.xl2)),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const PathIcon(_bellPath, size: 20, color: AppColors.brand600),
              if (unread > 0)
                Positioned(
                  top: 9,
                  right: 11,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.wrong500,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const _bellPath = AppHeader._bell;
