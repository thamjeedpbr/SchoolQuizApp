import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/auth_store.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/leaderboard/leaderboard_widgets.dart';
import '../../widgets/shared.dart';

/// One board at a time - the port of pages/app/leaderboards.vue.
///
/// Opens on the state, this month - the broadest board there is - and only the
/// chosen board is loaded. Two controls: scope and period. The exam is the
/// child's own scholarship category, from their profile; there is no subject
/// filter and no class scope (see SCOPES on the web for why).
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
  LeaderboardOption(RankScope.school, 'My school', '🏫'),
  LeaderboardOption(RankScope.subDistrict, 'Sub-district', '📍'),
  LeaderboardOption(RankScope.district, 'District', '🗺️'),
  LeaderboardOption(RankScope.state, 'State', '🏛️'),
];

const _periods = [
  LeaderboardOption(RankPeriod.daily, 'Today'),
  LeaderboardOption(RankPeriod.weekly, 'This week'),
  LeaderboardOption(RankPeriod.monthly, 'This month'),
  LeaderboardOption(RankPeriod.allTime, 'All time'),
];

class _LeaderboardsScreenState extends State<LeaderboardsScreen> {
  final _board = GlobalKey<LeaderboardBoardCardState>();

  late String _scope = _pick(widget.query['scope'], _scopes, RankScope.state);
  late String _period = _pick(widget.query['period'], _periods, RankPeriod.monthly);

  /// A query naming a board no longer offered (`overall`) falls back.
  static String _pick(String? value, List<LeaderboardOption> options, String fallback) =>
      options.any((o) => o.value == value) ? value! : fallback;

  @override
  Widget build(BuildContext context) {
    final student = context.watch<AuthStore>().student;

    // The child's own scholarship board, not a choice. Null is the whole field.
    final examCategoryId = student?.examCategory?.id;
    final examName = student?.examCategory?.shortName ?? student?.examCategory?.name;

    final current = _scopes.firstWhere((s) => s.value == _scope);

    // "LSS · This month" under the title - the board, said as a sentence.
    final summary = [
      ?examName,
      _periods.firstWhere((p) => p.value == _period).label,
    ].where((s) => s.isNotEmpty).join(' · ');

    return AppPage(
      onRefresh: () async => _board.currentState?.load(silent: true),
      children: [
        const SizedBox(height: 8),
        AppHeroHeader(title: 'Leaderboards', subtitle: summary.isEmpty ? null : summary),
        const SizedBox(height: 16),
        LeaderboardFilters(
          scopes: _scopes,
          periods: _periods,
          scope: _scope,
          period: _period,
          onScope: (v) => setState(() => _scope = v),
          onPeriod: (v) => setState(() => _period = v),
        ),
        const SizedBox(height: 16),
        LeaderboardBoardCard(
          key: _board,
          scope: _scope,
          period: _period,
          examCategoryId: examCategoryId,
          title: current.label,
          emoji: current.emoji,
          limit: 10,
        ),
        // Under the board: a footnote to that card, pulled tight to it.
        const SizedBox(height: 12),
        LeaderboardFreshnessNote(period: _period),
      ],
    );
  }
}
