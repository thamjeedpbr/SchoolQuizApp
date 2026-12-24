import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../config.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'common.dart';

/// The quick-link strip at the foot of the home screen
/// (`DashboardActionGrid.vue`): Rewards, Progress, Updates - three doors - and
/// Invite, the one action, last.
///
/// One white panel with dividers, no shadow per tile, four columns at every
/// width.
class DashboardActionGrid extends StatefulWidget {
  const DashboardActionGrid({super.key, this.unread = 0});
  final int unread;

  @override
  State<DashboardActionGrid> createState() => _DashboardActionGridState();
}

enum _ShareState { idle, failed }

class _DashboardActionGridState extends State<DashboardActionGrid> {
  _ShareState _state = _ShareState.idle;
  Timer? _clear;

  @override
  void dispose() {
    _clear?.cancel();
    super.dispose();
  }

  /// `useShareApp` - the system share sheet with the public site. Dismissing
  /// the sheet is not a failure; only an error says "Try again".
  Future<void> _share() async {
    const text = 'Learn with me on Hywill — quiz practice for the LSS and USS scholarship exams.';
    try {
      await SharePlus.instance.share(
        ShareParams(text: '$text ${AppConfig.siteUrl}', subject: 'Hywill Learning'),
      );
      if (mounted) setState(() => _state = _ShareState.idle);
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = _ShareState.failed);
      _clear?.cancel();
      _clear = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _state = _ShareState.idle);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = widget.unread;

    return UiCard(
      padded: false,
      child: ClipRRect(
        borderRadius: AppRadii.cardBorder,
        child: Semantics(
          container: true,
          label: 'Quick links',
          child: EqualRow(
            divider: const VerticalDivider(width: 1, thickness: 1, color: AppColors.ink200),
            children: [
              _Tile(
                icon: 'rewards',
                emoji: '🎁',
                ring: AppColors.accent400,
                title: 'Rewards',
                onTap: () => openPath(context, '/app/rewards'),
              ),
              _Tile(
                icon: 'progress',
                emoji: '📈',
                ring: AppColors.brand500,
                title: 'Progress',
                onTap: () => openPath(context, '/app/progress'),
              ),
              _Tile(
                icon: 'updates',
                emoji: '📣',
                ring: AppColors.brand600,
                title: 'Updates',
                note: unread > 0 ? '$unread new' : null,
                onTap: () => openPath(context, '/app/notifications'),
              ),
              _Tile(
                icon: 'invite',
                emoji: '🤝',
                ring: AppColors.pink500,
                title: 'Invite',
                note: _state == _ShareState.failed ? 'Try again' : null,
                liveNote: true,
                onTap: _share,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.emoji,
    required this.ring,
    required this.title,
    this.note,
    required this.onTap,
    this.liveNote = false,
  });

  final String icon;
  final String emoji;
  final Color ring;
  final String title;
  /// Only when there is something to say: unread updates, a failed share.
  final String? note;
  final VoidCallback onTap;
  final bool liveNote;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: note == null ? title : '$title. $note',
      liveRegion: liveNote,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.brand100,
          highlightColor: AppColors.brand50,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                UiIcon(
                  icon,
                  size: 40,
                  fallback: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
                    child: Emoji(emoji, size: 16),
                  ),
                ),
                const SizedBox(height: 4),
                // Shrinks rather than cuts, at large text sizes on a small phone.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w800, color: AppColors.ink900, height: 1.25),
                  ),
                ),
                if (note case final note?) ...[
                  const SizedBox(height: 4),
                  Text(
                    note,
                    textAlign: TextAlign.center,
                    style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.brand700, height: 1.25),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
