// "Want to keep playing?" - the one popup a lapsed family sees when the
// server answers SUBSCRIPTION_REQUIRED (HTTP 402).
//
// A lapsed account (never subscribed, or the plan ran out) may still play the
// daily quiz. Anything else that would hand out or grade a question - the feed,
// a journey replay, a quiz set, an answer - is refused with that code, and
// ApiClient calls [SubscriptionRequiredPrompt.show] from one place rather than
// every screen discovering it separately.
//
// Debounced: a screen that fires two requests at once (load the next question
// AND submit) still opens one sheet, and a sheet closed a moment ago does not
// spring straight back on the next retry.

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

/// Where "See plans" goes.
const subscriptionPath = '/app/subscription';

/// The web popup's words (`AppPlansPrompt.vue`). True whether or not the child
/// has played today's daily quiz yet: the server refuses both the same way.
const subscriptionRequiredTitle = 'Want to keep playing?';
const subscriptionRequiredBody =
    'Without a plan, your free play is one Daily Quiz a day. Subscribe to unlock everything!';

const _perks = [
  ('♾️', 'Unlimited questions, every day'),
  ('🗺️', 'Your whole Learning Journey'),
  ('🏆', 'Every quiz type and the leaderboards'),
];

abstract final class SubscriptionRequiredPrompt {
  static bool _open = false;
  static DateTime? _closedAt;

  /// How long after closing before the sheet may open again.
  static const cooldown = Duration(seconds: 4);

  /// Opens the sheet over whatever is showing, unless it is already open, was
  /// just closed, or the child is already on the plans page. True when this
  /// call is the one that opens it.
  static bool show() {
    if (_open) return false;
    final closed = _closedAt;
    if (closed != null && DateTime.now().difference(closed) < cooldown) return false;

    // Claimed now, before the frame, so a second 402 in the same tick is a no-op.
    _open = true;
    scheduleMicrotask(() {
      final context = rootNavigatorKey.currentContext;
      if (context == null || !context.mounted) {
        _open = false;
        return;
      }

      final path = GoRouter.maybeOf(context)?.state.uri.path;
      if (path == subscriptionPath) {
        _open = false;
        return;
      }

      showUiModal<void>(
        context,
        builder: (sheet) => _SubscriptionRequiredSheet(
          onPlans: () {
            Navigator.of(sheet).pop();
            final root = rootNavigatorKey.currentContext;
            if (root != null && root.mounted) openPath(root, subscriptionPath);
          },
          onLater: () => Navigator.of(sheet).pop(),
        ),
      ).whenComplete(() {
        _open = false;
        _closedAt = DateTime.now();
      });
    });
    return true;
  }
}

class _SubscriptionRequiredSheet extends StatelessWidget {
  const _SubscriptionRequiredSheet({required this.onPlans, required this.onLater});

  final VoidCallback onPlans;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);

    // The ticket: gold because it stands for something to be won.
    Widget badge = Container(
      width: 72,
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.warm,
        border: Border.all(color: AppColors.white, width: 4),
        boxShadow: AppShadows.lift,
      ),
      child: const Emoji('🎟️', size: 34),
    );
    if (!reduce) {
      badge = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Motion.bounce,
        child: badge,
        builder: (_, k, child) => Transform.scale(
          scale: 0.6 + 0.4 * k,
          child: Transform.rotate(angle: (1 - k) * -0.35, child: child),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 12, 24, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The grab handle says "this slides away".
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: AppColors.ink200, borderRadius: AppRadii.pillBorder),
            ),
          ),
          const SizedBox(height: 20),
          Center(child: ExcludeSemantics(child: badge)),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              subscriptionRequiredTitle,
              textAlign: TextAlign.center,
              style: AppText.display(size: AppText.xl2, color: AppColors.ink900),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subscriptionRequiredBody,
            textAlign: TextAlign.center,
            style: AppText.body(size: AppText.base, color: AppColors.ink600, height: 1.5),
          ),
          const SizedBox(height: 16),
          for (final (emoji, text) in _perks) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      boxShadow: AppShadows.card,
                    ),
                    child: Emoji(emoji, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          UiButton(label: 'See plans', size: UiButtonSize.lg, block: true, onPressed: onPlans),
          const SizedBox(height: 8),
          UiButton(label: 'Maybe later', variant: UiButtonVariant.ghost, block: true, onPressed: onLater),
        ],
      ),
    );
  }
}
