import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../../widgets/dashboard/common.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/reward/reward_badge_tile.dart';
import '../../widgets/ui/ui.dart';
import '../../services/features.dart';

/// Badges: every one there is, earned or not, with progress towards the rest -
/// the port of pages/app/rewards.vue.
///
/// The daily-login reward that used to lead this screen is gone on the web, and
/// so it is not here either: a claim button is an action, and this is a record.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  List<BadgeProgress> _badges = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final data = await context.read<ApiClient>().get('me/badges');
      if (!mounted) return;
      setState(() {
        _badges = asList(data, BadgeProgress.fromJson);
        _failed = false;
      });
    } catch (e) {
      // A plan that lapsed since the account was read: the plans page, not an error.
      if (mounted && Features.followLock(context, e)) return;
      if (mounted && !silent) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final earned = _badges.where((b) => b.earned).length;
    // Earned first: what a child came to see. The server's order holds within each half.
    final badges = [..._badges.where((b) => b.earned), ..._badges.where((b) => !b.earned)];
    final columns = MediaQuery.sizeOf(context).width >= 640 ? 3 : 2;

    return AppPage(
      onRefresh: () => _load(silent: true),
      children: [
        const SizedBox(height: 8),
        AppHeroHeader(
          title: 'Rewards',
          back: true,
          subtitle: _loading ? null : '$earned of ${_badges.length} badges earned',
          child: _loading || _badges.isEmpty
              ? null
              : UiProgressBar(
                  value: earned / _badges.length * 100,
                  tone: UiBarTone.accent,
                  track: AppColors.white.withValues(alpha: 0.25),
                ),
        ),
        const SizedBox(height: 24),
        if (_loading) ...[
          // The shape of what is coming: a grid of tiles.
          EqualGrid(
            columns: columns,
            gap: 12,
            children: [for (var i = 0; i < 6; i++) const UiSkeleton(height: 168, radius: AppRadii.card)],
          ),
        ] else if (_failed)
          UiLoadFailed('We could not load your badges. Check your connection and try again.', onRetry: _load)
        else ...[
          Semantics(
            header: true,
            child: Text('Badges', style: AppText.display(size: 18, color: AppColors.ink900)),
          ),
          const SizedBox(height: 12),
          if (_badges.isNotEmpty)
            for (var start = 0; start < badges.length; start += columns) ...[
              if (start > 0) const SizedBox(height: 12),
              // A grid row: every tile in it as tall as the tallest.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: 12),
                      Expanded(
                        child: start + c < badges.length
                            ? RewardBadgeTile(key: ValueKey(badges[start + c].id), badge: badges[start + c])
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ),
            ]
          else
            UiCard(
              child: UiEmptyState(
                emoji: '🏅',
                title: 'No badges yet',
                description: 'Badges arrive as you answer, master a subject and reach big scores.',
                child: UiButton(label: 'Start answering', onPressed: () => context.push('/app/play')),
              ),
            ),
        ],
      ],
    );
  }
}
