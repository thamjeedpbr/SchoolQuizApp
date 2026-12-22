import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart' show rootNavigatorKey;
import 'package:hywill/widgets/leaderboard/leaderboard_widgets.dart';
import 'package:hywill/widgets/subscription/subscription_required_prompt.dart';

/// A board of [count] children, none of them the caller; the caller is 42nd.
class _FakeApi extends ApiClient {
  _FakeApi() : super(tokenProvider: () => 't');

  static const count = 12;
  final gets = <String, Query?>{};

  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    final rows = [
      for (var i = 1; i <= count; i++)
        {
          'rank': i,
          'points': 1000 - i * 10,
          'accuracy': 80,
          'student': {'id': i, 'name': 'CHILD $i'},
          'is_me': false,
        },
    ];
    return Paginated(rows.map(fromJson).toList(), ApiMeta(currentPage: 1, perPage: 10, total: 120, lastPage: 12));
  }

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    gets[path] = query;
    if (path == 'me/rank') {
      return {
        'period': query?['period'],
        'ranks': {
          '${query?['scope']}': {'rank': 42, 'points': 310, 'accuracy': 70, 'out_of': 120},
        },
      };
    }
    fail('unexpected GET $path');
  }
}

Widget _host(ApiClient api, Widget child) => Provider<ApiClient>.value(
      value: api,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  testWidgets('the top three stand on the podium and the child outside the list is found', (tester) async {
    final api = _FakeApi();
    LeaderboardOutside? outside;

    await tester.pumpWidget(_host(
      api,
      LeaderboardBoardCard(
        scope: RankScope.state,
        period: RankPeriod.allTime,
        title: 'State · All time',
        emoji: '🏛️',
        onOutside: (o) => outside = o,
      ),
    ));
    await tester.pumpAndSettle();

    // Podium places and the rows below it.
    expect(find.bySemanticsLabel(RegExp(r'^Place 1: CHILD 1,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Place 2: CHILD 2,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Place 3: CHILD 3,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Rank 4: CHILD 4,')), findsOneWidget);
    expect(find.text('Show all 120'), findsOneWidget);

    // Not among the rows: the screen is told where the child stands.
    expect(api.gets['me/rank'], containsPair('scope', RankScope.state));
    expect(api.gets['me/rank'], containsPair('period', RankPeriod.allTime));
    expect(outside?.standing?.rank, 42);
  });

  testWidgets('the filter sheet hands back the scope and period chosen', (tester) async {
    (String, String)? picked;
    const scopes = [
      LeaderboardOption(RankScope.school, 'My school', '🏫'),
      LeaderboardOption(RankScope.district, 'District', '🗺️'),
      LeaderboardOption(RankScope.state, 'State', '🏛️'),
    ];
    const periods = [
      LeaderboardOption(RankPeriod.weekly, 'This week'),
      LeaderboardOption(RankPeriod.allTime, 'All time'),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => LeaderboardFilterButton(
            summary: 'State · All time',
            onTap: () async {
              picked = await showLeaderboardFilterSheet(
                context,
                scopes: scopes,
                periods: periods,
                scope: RankScope.state,
                period: RankPeriod.allTime,
              );
            },
          ),
        ),
      ),
    ));

    expect(find.text('State · All time'), findsOneWidget);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('District'));
    await tester.tap(find.text('This week'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(picked, (RankScope.district, RankPeriod.weekly));
  });

  testWidgets('SUBSCRIPTION_REQUIRED opens one plans popup, and See plans goes to the plans page', (tester) async {
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/app/play',
      routes: [
        GoRoute(path: '/app/play', builder: (_, _) => const Scaffold(body: Text('PLAY'))),
        GoRoute(path: '/app/subscription', builder: (_, _) => const Scaffold(body: Text('PLANS'))),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    // Two refusals in the same moment: one sheet.
    expect(SubscriptionRequiredPrompt.show(), isTrue);
    expect(SubscriptionRequiredPrompt.show(), isFalse);
    await tester.pumpAndSettle();

    expect(find.text(subscriptionRequiredTitle), findsOneWidget);
    expect(find.text('Maybe later'), findsOneWidget);

    await tester.tap(find.text('See plans'));
    await tester.pumpAndSettle();

    expect(find.text(subscriptionRequiredTitle), findsNothing);
    expect(find.text('PLANS'), findsOneWidget);
  });
}
