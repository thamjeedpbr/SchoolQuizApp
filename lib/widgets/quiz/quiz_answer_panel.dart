// Port of QuizAnswerPanel.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../services/shuffle_options.dart';
import '../ui/ui.dart';
import 'quiz_blank_answer.dart';
import 'quiz_match_answer.dart';
import 'quiz_option_button.dart';

/// Chooses the right answer control for a question's type, and turns whatever
/// the child does into the exact payload `POST /answers` expects.
///
/// Give it `key: ValueKey(question.id)` - a new question means a blank slate.
class QuizAnswerPanel extends StatefulWidget {
  const QuizAnswerPanel({
    super.key,
    required this.question,
    required this.onChange,
    this.result,
    this.disabled = false,
  });

  final FeedQuestion question;

  /// The graded response, once it exists. Null while the student is deciding.
  final AnswerResult? result;
  final bool disabled;

  /// The payload for the API, or null when the answer is not complete yet.
  final ValueChanged<AnswerPayload?> onChange;

  @override
  State<QuizAnswerPanel> createState() => _QuizAnswerPanelState();
}

class _QuizAnswerPanelState extends State<QuizAnswerPanel> {
  int? _chosen;
  Map<String, int> _pairs = {};
  Map<String, String> _blanks = {};

  /// A new order each time a question is shown, held still until the next one.
  /// True/false keeps its order: two fixed sides are easier for a young child.
  late List<QuestionOption> _options = _ordered();

  List<QuestionOption> _ordered() {
    final q = widget.question;
    return q.type == QuestionType.trueFalse ? q.options : shuffleOptions(q.options);
  }

  @override
  void didUpdateWidget(QuizAnswerPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.question, widget.question)) _options = _ordered();
  }

  /// `correct_answer.option_ids`.
  List<int>? get _correctOptionIds {
    final r = widget.result;
    if (r == null) return null;
    final raw = r.correctAnswer['option_ids'];
    return raw is List ? raw.map((e) => asInt(e)).toList() : <int>[];
  }

  /// `correct_answer.pairs` - `{left: right}`. PHP sends a sequential map as
  /// a JSON list, so both shapes are read.
  Map<String, int>? get _correctPairs {
    final r = widget.result;
    if (r == null) return null;
    final raw = r.correctAnswer['pairs'];
    if (raw is List) return {for (var i = 0; i < raw.length; i++) '$i': asInt(raw[i])};
    if (raw is Map) return raw.map((k, v) => MapEntry('$k', asInt(v)));
    return {};
  }

  /// The correct word for each blank, keyed by its position. The backend builds
  /// a position -> word map, but Laravel drops numeric keys on the way out, so it
  /// arrives as a list in the order of the question's own blanks - not indexed by
  /// position. Older shapes with `accepted` lists are read too.
  Map<int, String>? get _correctBlanks {
    final r = widget.result;
    if (r == null) return null;
    final raw = r.correctAnswer['blanks'];

    String read(Object? v) => switch (v) {
          {'accepted': final List<Object?> words} => words.join(', '),
          final List<Object?> words => words.join(', '),
          final String word => word,
          _ => '',
        };

    final positions = widget.question.payload?.blanks ?? const <int>[];
    return {
      for (final (i, position) in positions.indexed)
        position: switch (raw) {
          final List<Object?> words => i < words.length ? read(words[i]) : '',
          final Map<Object?, Object?> words => read(words['$position']),
          _ => '',
        },
    };
  }

  AnswerPayload? _answer() {
    final q = widget.question;
    switch (q.type) {
      case QuestionType.mcq:
      case QuestionType.trueFalse:
      case QuestionType.imageIdentify:
        return _chosen == null ? null : {'option_id': _chosen};
      case QuestionType.match:
        final expected = q.payload?.left.length ?? 0;
        return expected > 0 && _pairs.length == expected ? {'pairs': Map<String, int>.from(_pairs)} : null;
      case QuestionType.fillBlank:
        final positions = q.payload?.blanks ?? const <int>[];
        final filled = positions.every((p) => (_blanks['$p'] ?? '').trim().isNotEmpty);
        return positions.isNotEmpty && filled ? {'blanks': Map<String, String>.from(_blanks)} : null;
    }
    return null;
  }

  void _changed() => widget.onChange(_answer());

  @override
  Widget build(BuildContext context) {
    final q = widget.question;

    switch (q.type) {
      case QuestionType.mcq:
      case QuestionType.imageIdentify:
      case QuestionType.trueFalse:
        return QuizOptionList(
          options: _options,
          value: _chosen,
          correctIds: _correctOptionIds,
          disabled: widget.disabled,
          pair: q.type == QuestionType.trueFalse,
          onChanged: (id) {
            setState(() => _chosen = id);
            _changed();
          },
        );
      case QuestionType.match when q.payload != null:
        return QuizMatchAnswer(
          payload: q.payload!,
          value: _pairs,
          correctPairs: _correctPairs,
          disabled: widget.disabled,
          onChanged: (v) {
            setState(() => _pairs = v);
            _changed();
          },
        );
      case QuestionType.fillBlank when q.payload != null:
        return QuizBlankAnswer(
          payload: q.payload!,
          value: _blanks,
          correctAnswers: _correctBlanks,
          isCorrect: widget.result?.isCorrect,
          disabled: widget.disabled,
          onChanged: (v) {
            setState(() => _blanks = v);
            _changed();
          },
        );
    }

    return const UiAlert(
      'This question type cannot be shown in this version of the app. Skip it and carry on.',
      tone: UiAlertTone.warning,
    );
  }
}
