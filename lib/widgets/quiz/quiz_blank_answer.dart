// Port of QuizBlankAnswer.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';

/// Fill in the blanks: one text box per blank.
///
/// The answers never reach the app before grading - the server sends
/// only the blank positions - so this cannot check anything. It collects text
/// and hands it over as `{blanks: {"1": "Kerala"}}`.
class QuizBlankAnswer extends StatefulWidget {
  const QuizBlankAnswer({
    super.key,
    required this.payload,
    required this.value,
    required this.onChanged,
    this.disabled = false,
    this.correctAnswers,
    this.isCorrect,
  });

  final QuestionPayload payload;
  final Map<String, String> value;
  final ValueChanged<Map<String, String>> onChanged;
  final bool disabled;

  /// After grading: the correct word for each blank, keyed by position.
  final Map<int, String>? correctAnswers;

  /// Null until graded, then the verdict for the whole question.
  final bool? isCorrect;

  @override
  State<QuizBlankAnswer> createState() => _QuizBlankAnswerState();
}

class _QuizBlankAnswerState extends State<QuizBlankAnswer> {
  final Map<int, TextEditingController> _controllers = {};
  final Map<int, FocusNode> _focus = {};

  TextEditingController _controller(int position) => _controllers.putIfAbsent(
        position,
        () => TextEditingController(text: widget.value['$position'] ?? ''),
      );

  FocusNode _node(int position) => _focus.putIfAbsent(position, FocusNode.new);

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _write(int position, String text) {
    widget.onChanged({...widget.value, '$position': text});
  }

  @override
  Widget build(BuildContext context) {
    final revealed = widget.isCorrect != null;
    final positions = widget.payload.blanks;

    final (Color toBorder, Color toFill, Color toText) = !revealed
        ? (AppColors.ink200, AppColors.white, AppColors.ink800)
        : widget.isCorrect!
            ? (AppColors.correct500, AppColors.correct50, AppColors.correct700)
            : (AppColors.wrong500, AppColors.wrong50, AppColors.wrong700);

    // `transition-colors`: border, fill and text ease to the verdict over 150ms.
    return TweenAnimationBuilder<_BoxColors>(
      tween: _BoxColorsTween(end: _BoxColors(toBorder, toFill, toText)),
      duration: Motion.of(context, Motion.fast),
      curve: Motion.standard,
      builder: (context, c, _) => _build(revealed, positions, c.border, c.fill, c.text),
    );
  }

  Widget _build(bool revealed, List<int> positions, Color border, Color fill, Color text) {
    OutlineInputBorder outline(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadii.xl2), borderSide: BorderSide(color: c, width: 2));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < positions.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Blank ${positions[i]}',
              style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink600),
            ),
          ),
          TextField(
            controller: _controller(positions[i]),
            focusNode: _node(positions[i]),
            enabled: !(widget.disabled || revealed),
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: i < positions.length - 1 ? TextInputAction.next : TextInputAction.done,
            onSubmitted: (_) {
              if (i < positions.length - 1) _node(positions[i + 1]).requestFocus();
            },
            onChanged: (t) => _write(positions[i], t),
            style: AppText.body(size: AppText.base, weight: FontWeight.w600, color: text),
            decoration: InputDecoration(
              hintText: 'Type your answer',
              hintStyle: AppText.body(size: AppText.base, weight: FontWeight.w400, color: AppColors.ink400),
              filled: true,
              fillColor: fill,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              enabledBorder: outline(border),
              disabledBorder: outline(border),
              focusedBorder: outline(revealed ? border : AppColors.brand500),
              border: outline(border),
            ),
          ),
          if (widget.correctAnswers?[positions[i]] case final word? when word.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: 'Correct answer: ', style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink600)),
                TextSpan(text: word),
              ]),
              style: AppText.body(size: AppText.sm, color: AppColors.ink600),
            ),
          ],
        ],
      ],
    );
  }
}

class _BoxColors {
  const _BoxColors(this.border, this.fill, this.text);
  final Color border;
  final Color fill;
  final Color text;
}

class _BoxColorsTween extends Tween<_BoxColors> {
  _BoxColorsTween({super.end});

  @override
  _BoxColors lerp(double t) => _BoxColors(
        Color.lerp(begin!.border, end!.border, t)!,
        Color.lerp(begin!.fill, end!.fill, t)!,
        Color.lerp(begin!.text, end!.text, t)!,
      );
}
