// Port of shared/utils/shuffleOptions.ts.

import 'dart:math';

import '../models/models.dart';

/// Options that point at each other by letter: "Both A and B", "A യും B യും".
/// Moving anything would make them wrong.
final _namesLetters = RegExp(
  r'\b[A-F]\b\)?\s*(?:,|&|\+|and|or|യും|ഉം)\s*\(?[A-F]\b',
  caseSensitive: false,
);

/// Options that speak about the ones before them: "All of the above", "ഇവയെല്ലാം".
final _namesTheOthers = RegExp(
  r'\bthe above\b|\b(?:all|none|both|neither|any) of (?:these|them)\b'
  r'|^\s*(?:all|none|both|neither)\s*\.?\s*$|ല്ലാം|ന്നുമല്ല|രണ്ടു(?:ം|മ)',
  caseSensitive: false,
);

/// The same options in a new random order, so a child who meets a question
/// again has to know the answer rather than remember "it was B".
///
/// Display only: answers are sent by option id. Call it once per showing, not
/// per build - the order must hold still while the child decides and while the
/// result is on screen.
///
/// "All of the above" stays where it was written, and a question whose options
/// name each other by letter is left alone.
List<QuestionOption> shuffleOptions(List<QuestionOption> options, [Random? random]) {
  if (options.any((o) => _namesLetters.hasMatch(o.body))) return [...options];

  bool fixed(QuestionOption o) => _namesTheOthers.hasMatch(o.body);

  final movable = [for (final o in options) if (!fixed(o)) o]..shuffle(random);
  final next = movable.iterator;

  return [
    for (final o in options)
      if (fixed(o)) o else (next..moveNext()).current,
  ];
}
