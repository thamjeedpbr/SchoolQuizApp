import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/dashboard/topper_certificate.dart';
import 'package:hywill/widgets/quiz/special_day.dart';

QuestionGroupDetail _day({required int attended, required bool earned, int? currentSet = 2}) =>
    QuestionGroupDetail.fromJson({
      'id': 7,
      'type': 'quiz',
      'name': 'Onam',
      'progress': {'total': 7, 'answered': 4, 'remaining': 3},
      'questions': [
        for (var i = 0; i < 2; i++) {'id': i + 1, 'type': 'mcq', 'text': 'Q$i', 'options': []},
      ],
      'sets': [
        {'number': 1, 'total': 5, 'attended': 5, 'correct': 4, 'points': 40, 'status': 'done'},
        {'number': 2, 'total': 2, 'attended': attended - 5, 'correct': 0, 'points': 0, 'status': 'current'},
      ],
      'current_set': currentSet,
      'report': {
        'total': 7,
        'attended': attended,
        'pending': 7 - attended,
        'correct': 4,
        'wrong': attended - 4,
        'percent': attended * 100 ~/ 7,
        'points': 40,
      },
      'certificate': {'enabled': true, 'earned': earned, 'completed_at': earned ? '2026-12-23T10:00:00+05:30' : null},
    });

Widget _done(QuestionGroupDetail group, {VoidCallback? onNext}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: SpecialDaySetDone(
        group: group,
        marks: const [true, true, false, true, true],
        points: 40,
        level: null,
        badges: const [],
        onNext: onNext ?? () {},
        onReport: () {},
      ),
    ),
  ),
);

void main() {
  testWidgets('after five, the next questions are one tap away and the certificate is not offered', (tester) async {
    var next = 0;
    await tester.pumpWidget(_done(_day(attended: 5, earned: false), onNext: () => next++));

    expect(find.text('You got 4 of 5 right and earned 40 points.'), findsOneWidget);
    expect(find.text('2 left until your certificate'), findsOneWidget);
    expect(find.text('Get my certificate'), findsNothing);

    await tester.ensureVisible(find.text('Next 2 questions'));
    await tester.tap(find.text('Next 2 questions'));
    expect(next, 1);
  });

  testWidgets('every question attended offers the certificate, and the missed ones', (tester) async {
    await tester.pumpWidget(_done(_day(attended: 7, earned: true, currentSet: null)));

    expect(find.text('You answered every question!'), findsOneWidget);
    expect(find.text('Get my certificate'), findsOneWidget);
    expect(find.text('Try the ones you missed'), findsOneWidget);
  });

  test('a completion certificate names the day, not a place', () {
    final data = CertificateData(
      name: 'Anu',
      title: null,
      completion: const DayCompletion(name: 'Onam', correct: 4, total: 7),
      exam: 'LSS',
      issuedOn: DateTime(2026, 12, 23),
    );

    expect(data.heading, 'Completed Onam');
    expect(data.standing, 'Answered all 7 questions, 4 right');
    expect(data.caption, startsWith('I finished Onam on Hywill!'));
  });

  test('an older API, with no sets, still opens as a plain set', () {
    final group = QuestionGroupDetail.fromJson({'id': 1, 'name': 'Old', 'questions': []});

    expect(group.report, isNull);
    expect(group.sets, isEmpty);
  });
}
