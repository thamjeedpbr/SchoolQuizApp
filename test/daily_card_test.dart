import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/dashboard/daily_card.dart';

DailyQuiz _quiz({required int answered, Duration left = const Duration(hours: 5, minutes: 20, seconds: 30)}) =>
    DailyQuiz.fromJson(jsonDecode(jsonEncode({
      'id': 1,
      'date': '2026-12-22',
      'total': 5,
      'answered': answered,
      'correct': 4,
      'is_complete': answered >= 5,
      'next_quiz_at': DateTime.now().add(left).toIso8601String(),
    })) as Map<String, dynamic>);

void main() {
  test('a finished daily quiz counts down to the next one', () {
    expect(nextDailyQuizIn(_quiz(answered: 5)), startsWith('05:20:'));
  });

  test('no clock before it is finished, or once the next one is open', () {
    expect(nextDailyQuizIn(null), isNull);
    expect(nextDailyQuizIn(_quiz(answered: 3)), isNull);
    expect(nextDailyQuizIn(_quiz(answered: 5, left: const Duration(seconds: -1))), isNull);
  });
}
