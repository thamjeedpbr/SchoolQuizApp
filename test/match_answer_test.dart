import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/quiz/quiz_match_answer.dart';
import 'package:hywill/widgets/quiz/quiz_match_guide.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _events = ['ചമ്പാരൻ സത്യാഗ്രഹം', 'നിസ്സഹകരണപ്രസ്ഥാനംആരംഭിച്ചവർഷംഏതാണെന്ന്കണ്ടെത്തുക'];
const _years = ['1920', '1917'];

QuestionPayload _payload(List<String> left, List<String> right) => QuestionPayload.fromJson({
      'left': left,
      'right': [
        for (final (i, body) in right.indexed) {'index': i, 'body': body},
      ],
    });

/// A narrow phone, with the child's pairs held as the answer panel holds them.
Future<Map<String, int>> _pump(
  WidgetTester tester, {
  Map<String, int>? correct,
  Map<String, int>? start,
  List<String> left = _events,
  List<String> right = _years,
  bool guideSeen = true,
}) async {
  SharedPreferences.setMockInitialValues({if (guideSeen) 'sq.match_guide_seen': true});
  tester.view.physicalSize = const Size(320, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final value = <String, int>{...?start};
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: StatefulBuilder(
          builder: (context, setState) => QuizMatchAnswer(
            payload: _payload(left, right),
            value: Map.of(value),
            correctPairs: correct,
            onChanged: (v) => setState(() {
              value
                ..clear()
                ..addAll(v);
            }),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return value;
}

Finder _chip(int id) => find.byKey(ValueKey('chip-$id'));
Finder _card(int id) => find.byKey(ValueKey('card-$id'));

Future<void> _drag(WidgetTester tester, Finder chip, Offset to) async {
  final gesture = await tester.startGesture(tester.getCenter(chip));
  await gesture.moveBy(const Offset(0, 30));
  await tester.pump();
  await gesture.moveTo(to);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an answer dragged onto a card is paired with it, without overflowing', (tester) async {
    final value = await _pump(tester);

    await _drag(tester, _chip(1), tester.getCenter(_card(0)));
    await _drag(tester, _chip(0), tester.getCenter(_card(1)));

    expect(value, {'0': 1, '1': 0});
    expect(find.text('All placed. Check your answer.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the answers stay in reach while the cards scroll under them', (tester) async {
    final value = await _pump(
      tester,
      left: [for (var i = 0; i < 20; i++) 'A rather long event number $i'],
      right: const ['1920', '1917'],
    );
    final before = tester.getTopLeft(_chip(1)).dy;

    await tester.drag(_card(3), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_card(0)).dy, lessThan(0));
    expect(tester.getTopLeft(_chip(1)).dy, closeTo(before, 1));

    // Still tappable where it is drawn, not where it was laid out.
    await tester.tap(_chip(1));
    await tester.pumpAndSettle();
    await tester.tap(_card(5));
    await tester.pumpAndSettle();
    expect(value, {'5': 1});
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping works both ways round', (tester) async {
    final value = await _pump(tester);

    await tester.tap(_chip(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_events[0]));
    await tester.pumpAndSettle();
    expect(value, {'0': 1});

    await tester.tap(find.text(_events[1]));
    await tester.pumpAndSettle();
    await tester.tap(_chip(0));
    await tester.pumpAndSettle();
    expect(value, {'0': 1, '1': 0});
  });

  testWidgets('a placed answer moves to another card, or comes off when dragged away', (tester) async {
    final value = await _pump(tester, start: {'0': 1, '1': 0});

    await _drag(tester, _chip(1), tester.getCenter(_card(1)));
    expect(value, {'1': 1});

    await _drag(tester, _chip(1), const Offset(160, 880));
    expect(value, isEmpty);
  });

  testWidgets('the shorter side is dragged even when it is the left one', (tester) async {
    final value = await _pump(tester, left: _years, right: _events);

    // 1917 is left item 1, its event right item 0: still left to right.
    await _drag(tester, _chip(1), tester.getCenter(_card(0)));

    expect(value, {'1': 0});
  });

  testWidgets('once graded, a wrong pair shows the right answer', (tester) async {
    await _pump(tester, start: {'0': 0, '1': 1}, correct: {'0': 1, '1': 0});

    expect(find.text('Right answer: 1917'), findsOneWidget);
    expect(find.text('Right answer: 1920'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the guide shows the first time only, and the i button brings it back', (tester) async {
    await _pump(tester, guideSeen: false);
    expect(find.byType(QuizMatchGuide), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.byType(QuizMatchGuide), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('sq.match_guide_seen'), isTrue);

    await tester.tap(find.byKey(const ValueKey('match-guide-button')));
    await tester.pump();
    expect(find.byType(QuizMatchGuide), findsOneWidget);
  });
}
