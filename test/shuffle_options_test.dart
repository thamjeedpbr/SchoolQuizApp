import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/services/shuffle_options.dart';
import 'package:hywill/widgets/quiz/quiz_answer_panel.dart';
import 'package:hywill/widgets/quiz/quiz_option_button.dart';
import 'package:material_ui/material_ui.dart';

List<QuestionOption> _options(List<String> bodies) =>
    [for (var i = 0; i < bodies.length; i++) QuestionOption(id: i + 1, body: bodies[i])];

List<int> _ids(List<QuestionOption> options) => [for (final o in options) o.id];

/// Every order seen over many showings.
Set<String> _orders(List<String> bodies) =>
    {for (var seed = 0; seed < 200; seed++) _ids(shuffleOptions(_options(bodies), Random(seed))).join()};

void main() {
  test('every option is kept, and each can land in any place', () {
    final orders = _orders(['4', '6', '8', '10']);

    expect(orders.every((o) => (o.split('')..sort()).join() == '1234'), isTrue);
    for (var place = 0; place < 4; place++) {
      expect({for (final o in orders) o[place]}, {'1', '2', '3', '4'});
    }
  });

  test('an option about the others stays where it was written', () {
    for (final last in ['All of the above', 'None of these', 'ഇവയെല്ലാം', 'ഇവയൊന്നുമല്ല']) {
      final orders = _orders(['Cat', 'Dog', 'Cow', last]);
      expect(orders.every((o) => o.endsWith('4')), isTrue, reason: last);
      expect(orders.length, 6, reason: last);
    }
  });

  test('options that name letters are left alone', () {
    for (final last in ['Both A and B', '(a) and (b)', 'A യും B യും']) {
      expect(_orders(['Cat', 'Dog', 'Cow', last]), {'1234'}, reason: last);
    }
  });

  testWidgets('the order holds still while choosing', (tester) async {
    final question = FeedQuestion(
      id: 1,
      type: QuestionType.mcq,
      difficulty: 'easy',
      body: '?',
      subjectId: 1,
      options: _options(['4', '6', '8', '10']),
    );
    AnswerPayload? sent;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: QuizAnswerPanel(question: question, onChange: (a) => sent = a)),
    ));

    List<int> shown() => _ids(tester.widget<QuizOptionList>(find.byType(QuizOptionList)).options);
    final before = shown();

    await tester.tap(find.text('8'));
    await tester.pump();

    expect(shown(), before);
    expect(sent, {'option_id': 3});
    await tester.pump(const Duration(seconds: 1));
  });
}
