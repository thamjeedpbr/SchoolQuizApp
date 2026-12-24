import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart' show rootNavigatorKey;
import 'package:hywill/widgets/leaderboard/leaderboard_widgets.dart';
import 'package:hywill/widgets/subscription/subscription_required_prompt.dart';

/// A board of [count] children. With [me] unset the API is one from before the
/// ten-place cap: no `meta.me`, so the card asks `me/rank` (the caller is 42nd).
class _FakeApi extends ApiClient {
  _FakeApi({this.count = 10, this.mine = 0, this.me = _absent, this.certificate}) : super(tokenProvider: () => 't');

  /// `title` of `me/certificate`.
  final Map<String, dynamic>? certificate;

  static const _absent = Object();

  final int count;

  /// Which row is the caller's (1-based); 0 for none.
  final int mine;

  /// `meta.me` as sent, or [_absent] for an API that sends none.
  final Object? me;

  final gets = <String, Query?>{};
  Query? listQuery;

  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    listQuery = query;
    final rows = [
      for (var i = 1; i <= count; i++)
        {
          'rank': i,
          'points': 1000 - i * 10,
          'accuracy': 80,
          'student': {'id': i, 'name': 'CHILD $i'},
          'is_me': i == mine,
        },
    ];
    final meta = {
      'current_page': 1,
      'per_page': 10,
      'total': count,
      'last_page': 1,
      'out_of': 120,
      if (!identical(me, _absent)) 'me': me,
    };
    return Paginated(rows.map(fromJson).toList(), ApiMeta.fromJson(meta));
  }

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    gets[path] = query;
    if (path == 'me/certificate') return {'certificates_enabled': true, 'title': certificate};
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

Widget _card(ValueChanged<LeaderboardOutside?> onOutside) => LeaderboardBoardCard(
      scope: RankScope.state,
      period: RankPeriod.allTime,
      title: 'State · All time',
      icon: 'scope-state',
      emoji: '🏛️',
      onOutside: onOutside,
    );

void main() {
  testWidgets('the top ten only, and the child ranked below them gets their own place', (tester) async {
    final api = _FakeApi(
      count: 12, // a server that sent too many: still ten on screen
      me: {'rank': 42, 'points': 310, 'accuracy': 70, 'student': {'id': 99, 'name': 'ME'}, 'is_me': true},
    );
    LeaderboardOutside? outside;

    await tester.pumpWidget(_host(api, _card((o) => outside = o)));
    await tester.pumpAndSettle();

    // Podium places and the rows below it, up to the tenth and no further.
    expect(find.bySemanticsLabel(RegExp(r'^Place 1: CHILD 1,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Place 2: CHILD 2,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Place 3: CHILD 3,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Rank 4: CHILD 4,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Rank 10: CHILD 10,')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Rank 11: ')), findsNothing);
    expect(find.textContaining('Show all'), findsNothing);
    expect(api.listQuery, containsPair('per_page', 10));

    // Their place comes with the board - no second request.
    expect(api.gets.containsKey('me/rank'), isFalse);
    expect(outside?.standing?.rank, 42);
    expect(outside?.standing?.points, 310);
    expect(outside?.standing?.outOf, 120);
  });

  testWidgets('a child inside the top ten is highlighted in place, not repeated', (tester) async {
    final api = _FakeApi(mine: 5, me: null);
    var outside = const LeaderboardOutside(null) as LeaderboardOutside?;

    await tester.pumpWidget(_host(api, _card((o) => outside = o)));
    await tester.pumpAndSettle();

    expect(find.text('You: #5'), findsOneWidget);
    expect(outside, isNull);
  });

  testWidgets('a certificate is offered on the child\'s own place, row or podium, and only then', (tester) async {
    Map<String, dynamic> title(int rank) => {'scope': 'state', 'period': 'all_time', 'rank': rank, 'out_of': 120};

    for (final mine in [2, 7]) {
      await tester.pumpWidget(_host(_FakeApi(mine: mine, me: null, certificate: title(mine)), _card((_) {})));
      await tester.pumpAndSettle();
      expect(find.text(mine <= 3 ? 'Get my certificate' : 'Certificate'), findsOneWidget, reason: 'place $mine');
      expect(find.text('YOU'), findsOneWidget, reason: 'place $mine');
      await tester.pumpWidget(const SizedBox());
    }

    // Certificates switched off: the API sends no title.
    await tester.pumpWidget(_host(_FakeApi(mine: 7, me: null), _card((_) {})));
    await tester.pumpAndSettle();
    expect(find.textContaining('ertificate'), findsNothing);
  });

  testWidgets('a child not on the board gets no rank', (tester) async {
    final api = _FakeApi(me: null);
    LeaderboardOutside? outside;

    await tester.pumpWidget(_host(api, _card((o) => outside = o)));
    await tester.pumpAndSettle();

    expect(api.gets.containsKey('me/rank'), isFalse);
    expect(outside, isNotNull);
    expect(outside?.standing, isNull);
  });

  testWidgets('an API older than the cap: the child outside the list is found through me/rank', (tester) async {
    final api = _FakeApi();
    LeaderboardOutside? outside;

    await tester.pumpWidget(_host(api, _card((o) => outside = o)));
    await tester.pumpAndSettle();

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
    await tester.tap(find.text('Show this board'));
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

    // The test screen is shorter than any phone.
    await tester.ensureVisible(find.text('See plans'));
    await tester.tap(find.text('See plans'));
    await tester.pumpAndSettle();

    expect(find.text(subscriptionRequiredTitle), findsNothing);
    expect(find.text('PLANS'), findsOneWidget);
  });
}
