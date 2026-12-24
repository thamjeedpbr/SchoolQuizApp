import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/quiz/quiz_answer_panel.dart';
import 'package:material_ui/material_ui.dart';

/// A fill-in-the-blank question, before grading and then after it.
Future<void> _grade(WidgetTester tester, List<int> positions, Object? blanks, {bool correct = false}) async {
  final question = FeedQuestion.fromJson({
    'id': 1,
    'type': 'fill_blank',
    'body': 'Fill it in',
    'payload': {
      'blanks': [
        for (final p in positions) {'position': p},
      ],
    },
  });
  Widget panel(AnswerResult? result) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: QuizAnswerPanel(question: question, result: result, onChange: (_) {})),
        ),
      );

  await tester.pumpWidget(panel(null));
  expect(find.textContaining('Correct answer'), findsNothing);

  await tester.pumpWidget(panel(AnswerResult.fromJson({
    'question_id': 1,
    'is_correct': correct,
    'correct_answer': {'blanks': blanks},
  })));
  await tester.pumpAndSettle();
}

/// Every label on the panel, top to bottom.
List<String> _lines(WidgetTester tester) => [
      for (final t in tester.widgetList<RichText>(find.byType(RichText))) t.text.toPlainText(),
    ].where((t) => t.startsWith('Blank ') || t.startsWith('Correct answer')).toList();

void main() {
  for (final correct in [true, false]) {
    testWidgets('the correct word shows once graded, ${correct ? 'right' : 'wrong'}', (tester) async {
      await _grade(tester, [1], ['Kerala'], correct: correct);
      expect(_lines(tester), ['Blank 1', 'Correct answer: Kerala']);
    });
  }

  // What the API really sends: words in the order of the question's blanks,
  // wherever their positions start.
  for (final positions in [
    [0, 1],
    [1, 2],
    [2, 1],
  ]) {
    testWidgets('a list is matched by order, for positions $positions', (tester) async {
      await _grade(tester, positions, ['Kerala', 'India']);
      expect(_lines(tester), [
        'Blank ${positions[0]}',
        'Correct answer: Kerala',
        'Blank ${positions[1]}',
        'Correct answer: India',
      ]);
    });
  }

  testWidgets('a map is matched by position', (tester) async {
    await _grade(tester, [2, 1], {'1': 'Kerala', '2': 'India'});
    expect(_lines(tester), ['Blank 2', 'Correct answer: India', 'Blank 1', 'Correct answer: Kerala']);
  });

  testWidgets('a missing word shows only the verdict', (tester) async {
    await _grade(tester, [1, 2], ['']);
    expect(_lines(tester), ['Blank 1', 'Blank 2']);
    expect(tester.takeException(), isNull);
  });
}
