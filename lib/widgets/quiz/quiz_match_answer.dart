// Port of QuizMatchAnswer.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import 'quiz_option_button.dart';

/// Match the following: tap a left item, then tap its partner on the right.
///
/// Tap-to-pair rather than drag-and-drop: dragging is fiddly on a phone and
/// unusable with a screen reader. The answer is a map of left index to right
/// index - exactly what `POST /answers` wants: `{pairs: {"0": 2, "1": 0}}`.
class QuizMatchAnswer extends StatefulWidget {
  const QuizMatchAnswer({
    super.key,
    required this.payload,
    required this.value,
    required this.onChanged,
    this.disabled = false,
    this.correctPairs,
  });

  final QuestionPayload payload;
  final Map<String, int> value;
  final ValueChanged<Map<String, int>> onChanged;
  final bool disabled;

  /// The server's correct mapping, supplied only after grading.
  final Map<String, int>? correctPairs;

  @override
  State<QuizMatchAnswer> createState() => _QuizMatchAnswerState();
}

class _QuizMatchAnswerState extends State<QuizMatchAnswer> {
  int? _activeLeft;

  bool get _revealed => widget.correctPairs != null;

  int? _partnerOf(int left) => widget.value['$left'];

  int? _rightTakenBy(int right) {
    for (final e in widget.value.entries) {
      if (e.value == right) return int.tryParse(e.key);
    }
    return null;
  }

  void _chooseLeft(int index) {
    if (widget.disabled || _revealed) return;
    setState(() => _activeLeft = _activeLeft == index ? null : index);
  }

  void _chooseRight(int index) {
    if (widget.disabled || _revealed) return;

    // Nothing selected on the left: tapping a paired right item unpairs it.
    if (_activeLeft == null) {
      final owner = _rightTakenBy(index);
      if (owner != null) {
        final next = Map<String, int>.from(widget.value)..remove('$owner');
        widget.onChanged(next);
      }
      return;
    }

    final next = Map<String, int>.from(widget.value);

    // A right item belongs to one left item; claiming it frees the old owner.
    final previousOwner = _rightTakenBy(index);
    if (previousOwner != null) next.remove('$previousOwner');

    next['$_activeLeft'] = index;
    setState(() => _activeLeft = null);
    widget.onChanged(next);
  }

  OptionState _leftState(int index) {
    if (_revealed) {
      return widget.correctPairs!['$index'] == _partnerOf(index) ? OptionState.correct : OptionState.wrong;
    }
    if (_activeLeft == index) return OptionState.selected;
    return _partnerOf(index) != null ? OptionState.selected : OptionState.idle;
  }

  OptionState _rightState(int index) {
    final owner = _rightTakenBy(index);
    if (_revealed) {
      if (owner == null) return OptionState.muted;
      return widget.correctPairs!['$owner'] == index ? OptionState.correct : OptionState.wrong;
    }
    return owner != null ? OptionState.selected : OptionState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.payload.left;
    final right = widget.payload.right;
    final locked = widget.disabled || _revealed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _activeLeft == null
                ? 'Tap an item on the left, then tap its match on the right.'
                : 'Now tap its match on the right.',
            style: AppText.body(size: AppText.sm, color: AppColors.ink500),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < left.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    QuizOptionButton(
                      key: ValueKey('l-$i'),
                      label: left[i],
                      marker: '${i + 1}',
                      state: _leftState(i),
                      disabled: locked,
                      onSelect: () => _chooseLeft(i),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < right.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Builder(builder: (_) {
                      final item = right[i];
                      final owner = _rightTakenBy(item.index);
                      return QuizOptionButton(
                        key: ValueKey('r-${item.index}'),
                        label: item.body,
                        marker: owner != null ? '${owner + 1}' : '·',
                        state: _rightState(item.index),
                        disabled: locked,
                        onSelect: () => _chooseRight(item.index),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
