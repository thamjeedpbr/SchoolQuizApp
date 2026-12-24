import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/leaderboard/leaderboard_widgets.dart';
import 'package:hywill/widgets/shared.dart';

/// "Updated 5 minutes ago" under the leaderboard, from the API's
/// `meta.updated_at` / `meta.next_update_at`.
void main() {
  final now = DateTime.parse('2026-12-22T10:05:00+05:30');

  group('the wording', () {
    test('counts from the time the API gave', () {
      final text = leaderboardFreshnessText(
        RankPeriod.daily,
        LeaderboardFreshness(
          updatedAt: DateTime.parse('2026-12-22T10:00:00+05:30'),
          nextUpdateAt: DateTime.parse('2026-12-22T10:10:00+05:30'),
        ),
        now,
      );
      expect(text, 'Updated 5 minutes ago · next update in 5 minutes');
    });

    test('says hours for a nightly board', () {
      final text = leaderboardFreshnessText(
        RankPeriod.weekly,
        LeaderboardFreshness(
          updatedAt: DateTime.parse('2026-12-22T01:15:00+05:30'),
          nextUpdateAt: DateTime.parse('2026-12-23T01:15:00+05:30'),
        ),
        now,
      );
      expect(text, 'Updated 8 hours ago · next update in 15 hours');
    });

    test('a clock running ahead reads as just now, and a due board as a minute', () {
      final text = leaderboardFreshnessText(
        RankPeriod.daily,
        LeaderboardFreshness(updatedAt: DateTime.parse('2026-12-22T10:07:00+05:30')),
        now,
      );
      expect(text, 'Updated just now · next update in a minute');
    });

    test('falls back to words when the API sent no time', () {
      expect(
        leaderboardFreshnessText(RankPeriod.monthly, const LeaderboardFreshness(), now),
        startsWith('Ranks on this board are worked out in batches'),
      );
    });
  });

  test('ApiMeta reads the two times', () {
    final meta = ApiMeta.fromJson({
      'current_page': 1,
      'per_page': 10,
      'total': 0,
      'last_page': 1,
      'updated_at': '2026-12-22T10:00:00+05:30',
      'next_update_at': null,
    });
    expect(meta.updatedAt, DateTime.parse('2026-12-22T10:00:00+05:30'));
    expect(meta.nextUpdateAt, isNull);
  });

  testWidgets('the board card reports when its ranks were worked out', (tester) async {
    final updated = DateTime.now().subtract(const Duration(minutes: 3));
    LeaderboardFreshness? reported;

    await tester.pumpWidget(Provider<ApiClient>.value(
      value: _FakeApi(updated),
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LeaderboardBoardCard(
              scope: RankScope.state,
              period: RankPeriod.weekly,
              title: 'State',
              icon: 'scope-state',
              emoji: '🏛️',
              onFreshness: (f) => reported = f,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(reported?.updatedAt, updated);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LeaderboardFreshnessNote(period: RankPeriod.weekly, freshness: reported!)),
    ));
    expect(find.textContaining('Updated 3 minutes ago'), findsOneWidget);
  });
}

class _FakeApi extends ApiClient {
  _FakeApi(this.updated) : super(tokenProvider: () => 't');
  final DateTime updated;

  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    final rows = [
      {'rank': 1, 'points': 100, 'accuracy': 80, 'student': {'id': 1, 'name': 'ME'}, 'is_me': true},
    ];
    return Paginated(
      rows.map(fromJson).toList(),
      ApiMeta(currentPage: 1, perPage: 10, total: 1, lastPage: 1, updatedAt: updated),
    );
  }

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async => null;
}
