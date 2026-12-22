import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/screens/play/play_source.dart';
import 'package:hywill/services/features.dart';
import 'package:hywill/widgets/journey/journey_level_sheet.dart';
import 'package:hywill/widgets/journey/journey_node.dart';
import 'package:hywill/widgets/quiz/quiz_question_card.dart';
import 'package:hywill/widgets/quiz/quiz_verdict.dart';

class _FakeApi extends ApiClient {
  _FakeApi() : super(tokenProvider: () => 't');
  Query? query;

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    this.query = query;
    return [
      {'id': 1, 'type': 'mcq', 'difficulty': 'easy', 'body': 'Q', 'subject_id': 1, 'points': 5, 'is_new': true},
    ];
  }
}

Future<void> _show(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
          child: Scaffold(body: SingleChildScrollView(child: Center(child: child))),
        ),
      ),
    );

void main() {
  final journey = {
    'points_total': 274,
    'xp_total': 420,
    'new_questions': 12,
    'level': {'number': 3, 'title': 'Bright', 'xp_into_level': 120, 'xp_for_next': 600, 'xp_to_next': 180},
    'levels': [
      {'number': 1, 'title': 'Beginner', 'xp_required': 0, 'state': 'done', 'xp_to_unlock': 0, 'new_questions': 7},
      {'number': 17, 'title': null, 'xp_required': 21200, 'state': 'locked', 'xp_to_unlock': 20780, 'new_questions': 0},
    ],
  };

  test('the journey runs on XP, not leaderboard points', () {
    final j = Journey.fromJson(journey);

    expect(j.xpTotal, 420);
    expect(j.newQuestions, 12);
    expect(j.level.span, 300);
    expect(j.level.percent, 40);
    expect(j.levels.first.newQuestions, 7);
    expect(j.levels.first.withState('locked').newQuestions, 7);
  });

  test('a server from before XP still draws a journey', () {
    final j = Journey.fromJson({
      'points_total': 150,
      'level': {'number': 2, 'points_into_level': 50, 'points_for_next': 300, 'points_to_next': 150},
      'levels': [
        {'number': 3, 'points_required': 300, 'state': 'locked', 'points_to_unlock': 150},
      ],
    });

    expect(j.xpTotal, 150);
    expect(j.newQuestions, 0);
    expect(j.level.percent, 25);
    expect(j.levels.single.xpRequired, 300);
    expect(j.levels.single.xpToUnlock, 150);
  });

  test('new questions are asked for, and belong to the journey feature', () async {
    final api = _FakeApi();
    final feed = FeedSource(api, newOnly: true);
    await feed.loadNext(null, null);

    expect(api.query?['new'], 1);
    expect(feed.question?.isNew, isTrue);
    expect(Features.forPlay({'new': '1'}), [Feature.journey]);

    await FeedSource(api).loadNext(null, null);
    expect(api.query?['new'], isNull);
  });

  testWidgets('a level shows its new questions, and an unnamed one its XP', (tester) async {
    final levels = Journey.fromJson(journey).levels;
    final time = ValueNotifier<double>(0);
    addTearDown(time.dispose);

    await _show(
      tester,
      Column(
        children: [
          for (final l in levels)
            Padding(
              padding: const EdgeInsets.all(40),
              child: JourneyNode(level: l, tagOnLeft: false, time: time, onOpen: () {}),
            ),
        ],
      ),
    );

    expect(find.text('🆕 7 new'), findsOneWidget);
    expect(find.text('21,200 XP'), findsOneWidget);
    expect(find.text('⚡ 20,780 XP to go'), findsOneWidget);
    expect(find.text('👑'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sheet of a cleared level offers its new questions first', (tester) async {
    final j = Journey.fromJson(journey);
    String? went;

    await _show(
      tester,
      JourneyLevelSheetBody(level: j.levels.first, standing: j.level, onGo: (to) => went = to),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('7 new questions here'), findsOneWidget);
    await tester.tap(find.text('Play the new questions'));
    await tester.pumpAndSettle();
    expect(went, '/app/play?level=1');
  });

  testWidgets('an answer says what it added in XP', (tester) async {
    await _show(
      tester,
      const Column(
        children: [
          QuizVerdict(isCorrect: true, points: 15, xp: 20),
          QuizVerdict(isCorrect: false, xp: 2),
          QuizVerdict(isCorrect: true, points: 5),
          QuizQuestionCard(body: 'Q', isNew: true, child: SizedBox()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+15 points · +20 XP'), findsOneWidget);
    expect(find.text('You will see this one again later. · +2 XP for trying'), findsOneWidget);
    expect(find.text('+5 points'), findsOneWidget);
    expect(find.textContaining('New · extra XP'), findsOneWidget);
  });
}
