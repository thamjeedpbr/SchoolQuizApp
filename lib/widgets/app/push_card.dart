import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/push_service.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

const pushDismissedUntilKey = 'sq.push.dismissedUntil';

/// The way back for a phone that has notifications off (`AppPushCard.vue`).
///
/// There is no switch to turn them off, the phone's settings do that. With
/// [manage] (the profile) it is always there, and once they are on it only says
/// so; elsewhere (home, the inbox) it is gone when they are on, and "Not now"
/// hides it for 30 days.
class PushCard extends StatefulWidget {
  const PushCard({super.key, this.manage = false, this.margin = EdgeInsets.zero});

  final bool manage;

  /// Inside the card's own visibility, so a hidden card leaves no gap.
  final EdgeInsets margin;

  @override
  State<PushCard> createState() => _PushCardState();
}

/// The button that turns them on, here and in the sheet: working, or it failed.
mixin PushAction<T extends StatefulWidget> on State<T> {
  bool busy = false;
  bool failed = false;

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class PushFailedText extends StatelessWidget {
  const PushFailedText({super.key, this.textAlign});
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    'That did not work. Check your connection and try again.',
    textAlign: textAlign,
    style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600),
  );
}

class _PushCardState extends State<PushCard> with PushAction {
  void _dismiss() {
    final until = DateTime.now().add(const Duration(days: 30));
    context.read<SharedPreferences>().setInt(pushDismissedUntilKey, until.millisecondsSinceEpoch);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final push = context.watch<PushService>();
    final status = push.status;
    final dismissed =
        DateTime.now().millisecondsSinceEpoch < (context.read<SharedPreferences>().getInt(pushDismissedUntilKey) ?? 0);

    if (status == PushStatus.unavailable) return const SizedBox.shrink();
    final on = status == PushStatus.on;
    if (!widget.manage && (on || dismissed)) return const SizedBox.shrink();

    return Padding(
      padding: widget.margin,
      child: UiCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const UiIcon('notification', size: 48, fallback: Emoji('🔔', size: 28)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    on ? 'Notifications are on' : 'Notifications are off',
                    style: AppText.display(size: 16, weight: FontWeight.w700, color: AppColors.ink900),
                  ),
                  Text(
                    switch (status) {
                      PushStatus.on => 'You will hear about the Daily Quiz, badges and new levels.',
                      PushStatus.blocked =>
                        "Allow them for Hywill in your phone's settings, and hear about the Daily Quiz, badges and new levels.",
                      _ => 'Turn them on to hear about the Daily Quiz, badges and new levels.',
                    },
                    style: AppText.body(size: 14, color: AppColors.ink500),
                  ),
                  if (!on) ...[
                    if (failed) ...[const SizedBox(height: 4), const PushFailedText()],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        status == PushStatus.blocked
                            ? UiButton(label: 'Open settings', onPressed: () => run(push.openSettings))
                            : UiButton(label: 'Turn on', loading: busy, onPressed: () => run(push.enable)),
                        if (!widget.manage)
                          UiButton(label: 'Not now', variant: UiButtonVariant.ghost, onPressed: _dismiss),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
