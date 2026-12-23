import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/push_service.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

const pushDismissedUntilKey = 'sq.push.dismissedUntil';

/// The way back for a phone that has notifications off (`AppPushCard.vue`).
///
/// Nowhere to be seen once they are on: there is no switch to turn them off, the
/// phone's settings do that. With [manage] (the profile) it stays for as long as
/// they are off; elsewhere (home, the inbox) "Not now" hides it for 30 days.
class PushCard extends StatefulWidget {
  const PushCard({super.key, this.manage = false, this.margin = EdgeInsets.zero});

  final bool manage;

  /// Inside the card's own visibility, so a hidden card leaves no gap.
  final EdgeInsets margin;

  @override
  State<PushCard> createState() => _PushCardState();
}

class _PushCardState extends State<PushCard> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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

    final off = status == PushStatus.off || status == PushStatus.blocked;
    if (!off || (dismissed && !widget.manage)) return const SizedBox.shrink();

    return Padding(
      padding: widget.margin,
      child: UiCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(child: Text('🔔', style: TextStyle(fontSize: 28, height: 1))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notifications are off',
                    style: AppText.display(size: 16, weight: FontWeight.w700, color: AppColors.ink900),
                  ),
                  Text(
                    status == PushStatus.blocked
                        ? "Allow them for Hywill in your phone's settings, and hear about the Daily Quiz, badges and new levels."
                        : 'Turn them on to hear about the Daily Quiz, badges and new levels.',
                    style: AppText.body(size: 14, color: AppColors.ink500),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: 4),
                    Text(
                      'That did not work. Check your connection and try again.',
                      style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      status == PushStatus.blocked
                          ? UiButton(label: 'Open settings', onPressed: () => _run(push.openSettings))
                          : UiButton(label: 'Turn on', loading: _busy, onPressed: () => _run(push.enable)),
                      if (!widget.manage)
                        UiButton(label: 'Not now', variant: UiButtonVariant.ghost, onPressed: _dismiss),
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
