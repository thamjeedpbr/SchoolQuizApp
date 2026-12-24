import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../models/topper.dart';
import '../../state/auth_store.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/leaderboard/leaderboard_widgets.dart';
import '../../widgets/shared.dart';

/// One board at a time - the port of pages/app/leaderboards.vue.
///
/// Opens on the state, all time - the broadest board there is - and only the
/// chosen board is loaded. One control, a "Filter" button that says what is
/// showing ("State · All time") and opens a bottom sheet with the two choices:
/// who to rank against, and over what period. The exam is the child's own
/// scholarship category, from their profile; there is no subject filter and no
/// class scope (see SCOPES on the web for why).
///
/// The web keeps both filters in the URL; here they start from [query] and then
/// live in widget state.
class LeaderboardsScreen extends StatefulWidget {
  const LeaderboardsScreen({super.key, required this.query});
  final Map<String, String> query;

  @override
  State<LeaderboardsScreen> createState() => _LeaderboardsScreenState();
}

/// `grade` - "My class" - is deliberately absent: a class board is a small pool
/// where the bottom is visible. Everything from the school up is a target
/// rather than a verdict.
const _scopes = [
  LeaderboardOption(RankScope.school, 'My school', '🏫', 'scope-school'),
  LeaderboardOption(RankScope.subDistrict, 'Sub-district', '📍', 'scope-sub-district'),
  LeaderboardOption(RankScope.district, 'District', '🗺️', 'scope-district'),
  LeaderboardOption(RankScope.state, 'State', '🏛️', 'scope-state'),
];

const _periods = [
  LeaderboardOption(RankPeriod.daily, 'Today', '☀️', 'period-today'),
  LeaderboardOption(RankPeriod.weekly, 'This week', '📆', 'period-week'),
  LeaderboardOption(RankPeriod.monthly, 'This month', '🗓️', 'period-month'),
  LeaderboardOption(RankPeriod.allTime, 'All time', '🏆', 'period-all-time'),
];

class _LeaderboardsScreenState extends State<LeaderboardsScreen> {
  final _board = GlobalKey<LeaderboardBoardCardState>();

  late String _scope = _pick(widget.query['scope'], _scopes, RankScope.state);
  late String _period = _pick(widget.query['period'], _periods, RankPeriod.allTime);

  /// The child is not among the rows on screen: pin where they stand.
  LeaderboardOutside? _outside;

  /// Their certificate for the board on screen, for the pinned card's button.
  TopperTitle? _certificate;

  /// When the board on screen was worked out - reported by the card once it loads.
  LeaderboardFreshness _freshness = const LeaderboardFreshness();

  /// A query naming a board no longer offered (`overall`) falls back.
  static String _pick(String? value, List<LeaderboardOption> options, String fallback) =>
      options.any((o) => o.value == value) ? value! : fallback;

  Future<void> _openFilter() async {
    final picked = await showLeaderboardFilterSheet(
      context,
      scopes: _scopes,
      periods: _periods,
      scope: _scope,
      period: _period,
    );
    if (picked == null || !mounted) return;
    final (scope, period) = picked;
    if (scope == _scope && period == _period) return;
    setState(() {
      _scope = scope;
      _period = period;
      _outside = null;
      _certificate = null;
      _freshness = const LeaderboardFreshness();
    });
  }

  @override
  Widget build(BuildContext context) {
    final student = context.watch<AuthStore>().student;

    // The child's own scholarship board, not a choice. Null is the whole field.
    final examCategoryId = student?.examCategory?.id;
    final examName = student?.examCategory?.shortName ?? student?.examCategory?.name;

    final scope = _scopes.firstWhere((s) => s.value == _scope);
    final period = _periods.firstWhere((p) => p.value == _period);
    final outside = _outside;

    return Stack(
      children: [
        AppPage(
          onRefresh: () async => _board.currentState?.load(silent: true),
          children: [
            const SizedBox(height: 8),
            AppHeroHeader(
              title: 'Leaderboards',
              subtitle: [
                if (examName != null && examName.isNotEmpty) examName,
                scope.label,
                period.label,
              ].join(' · '),
            ),
            const SizedBox(height: 16),
            LeaderboardFilterButton(summary: '${scope.label} · ${period.label}', onTap: _openFilter),
            const SizedBox(height: 16),
            LeaderboardBoardCard(
              key: _board,
              scope: _scope,
              period: _period,
              examCategoryId: examCategoryId,
              title: '${scope.label} · ${period.label}',
              icon: scope.icon,
              emoji: scope.emoji,
              limit: 10,
              onOutside: (o) {
                if (mounted) setState(() => _outside = o);
              },
              onFreshness: (f) {
                if (mounted) setState(() => _freshness = f);
              },
              onCertificate: (t) {
                if (mounted) setState(() => _certificate = t);
              },
            ),
            // Under the board: a footnote to that card, pulled tight to it.
            const SizedBox(height: 12),
            LeaderboardFreshnessNote(period: _period, freshness: _freshness),
            // Room under the note for the pinned "You" card.
            if (outside != null) SizedBox(height: _certificate == null ? 84 : 120),
          ],
        ),
        if (outside != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 688),
                child: LeaderboardYouCard(
                  key: ValueKey('$_scope/$_period'),
                  outside: outside,
                  student: student,
                  onCertificate: switch (_certificate) {
                    final title? => () => showBoardCertificate(context, title),
                    null => null,
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}
