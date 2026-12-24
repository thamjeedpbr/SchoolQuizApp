import 'package:material_ui/material_ui.dart';

import '../../router.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// The four headline numbers in one white card - Level, Points, Accuracy, Rank
/// (`DashboardStatsRow.vue`). Level and Accuracy open the progress screen,
/// Rank the leaderboards; Points goes nowhere.
///
/// Every value may be empty: a child who registered a minute ago has no rank
/// and no answers, and gets dashes rather than a confident 0%.
class DashboardStatsRow extends StatelessWidget {
  const DashboardStatsRow({
    super.key,
    required this.level,
    required this.points,
    required this.accuracy,
    this.answered = 0,
    this.rank,
  });

  final int level;
  final int points;

  /// Per cent, 0-100.
  final double accuracy;
  final int answered;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final tiles = <_Stat>[
      _Stat('Level', 'level', '📊', AppColors.brand600, AppColors.brand600, '/app/progress', '$level'),
      _Stat('Points', 'points', '🏆', AppColors.accent400, AppColors.ink900, null, fmtNum(points)),
      _Stat('Accuracy', 'accuracy', '🎯', AppColors.teal500, AppColors.teal500, '/app/progress',
          answered > 0 ? '${accuracy.round()}' : '—',
          suffix: answered > 0 ? '%' : null),
      _Stat('Rank', 'rank', '👑', AppColors.info500, AppColors.info500, '/app/leaderboards',
          rank == null ? '—' : '#$rank'),
    ];

    return UiCard(
      padded: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final t in tiles) Expanded(child: _StatTile(stat: t))],
        ),
      ),
    );
  }
}

class _Stat {
  const _Stat(this.label, this.icon, this.emoji, this.ring, this.valueColor, this.to, this.value, {this.suffix});
  final String label;
  final String icon;
  final String emoji;
  final Color ring;
  final Color valueColor;
  final String? to;
  final String value;
  final String? suffix;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});
  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final valueStyle = AppText.display(size: AppText.lg, color: stat.valueColor, height: 1);

    final column = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          UiIcon(
            stat.icon,
            size: 44,
            fallback: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: stat.ring, shape: BoxShape.circle),
              child: Emoji(stat.emoji, size: 18),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            stat.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.ink600, height: 1.25),
          ),
          const SizedBox(height: 4),
          // A big total on a small phone shrinks to fit; it is never cut.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: stat.value,
                children: [
                  if (stat.suffix != null)
                    TextSpan(text: ' ${stat.suffix}', style: valueStyle.copyWith(fontSize: AppText.xs2)),
                ],
              ),
              maxLines: 1,
              style: valueStyle,
            ),
          ),
        ],
      ),
    );

    final semantics = '${stat.label}: ${stat.value}${stat.suffix ?? ''}';

    if (stat.to == null) {
      return Semantics(label: semantics, excludeSemantics: true, child: column);
    }

    return Semantics(
      label: semantics,
      button: true,
      excludeSemantics: true,
      child: Pressable(onTap: () => openPath(context, stat.to!), child: column),
    );
  }
}
