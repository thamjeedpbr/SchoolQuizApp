// Port of QuizOptionButton.vue and QuizOptionList.vue.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'quiz_motion.dart';

/// idle - not chosen, still answerable
/// selected - chosen, not yet submitted
/// correct - revealed as the right answer
/// wrong - revealed as the answer this student picked, and it was not right
/// muted - revealed, and irrelevant
enum OptionState { idle, selected, correct, wrong, muted }

/// One selectable answer - the single most important widget in the app.
///
/// Correct and wrong never rely on colour alone: each carries a tick or a
/// cross and a spoken label, so a colour-blind child can tell what happened.
class QuizOptionButton extends StatefulWidget {
  const QuizOptionButton({
    super.key,
    required this.label,
    this.marker,
    this.state = OptionState.idle,
    this.disabled = false,
    required this.onSelect,
  });

  final String label;

  /// "A", "B", "C"… or a custom marker. Null when the option is a big tile.
  final String? marker;
  final OptionState state;
  final bool disabled;
  final VoidCallback onSelect;

  @override
  State<QuizOptionButton> createState() => _QuizOptionButtonState();
}

class _QuizOptionButtonState extends State<QuizOptionButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;

    final (Color border, Color bg, List<BoxShadow>? ring) = switch (s) {
      OptionState.idle => (AppColors.ink200, AppColors.white, null),
      OptionState.selected => (
          AppColors.brand500,
          AppColors.brand50,
          const [BoxShadow(color: AppColors.brand200, spreadRadius: 2)],
        ),
      OptionState.correct => (AppColors.correct500, AppColors.correct50, null),
      OptionState.wrong => (AppColors.wrong500, AppColors.wrong50, null),
      OptionState.muted => (AppColors.ink200, AppColors.white, null),
    };

    final (Color mBorder, Color? mBg, Color mFg) = switch (s) {
      OptionState.idle => (AppColors.ink300, null, AppColors.ink500),
      OptionState.selected => (AppColors.brand500, AppColors.brand500, AppColors.white),
      OptionState.correct => (AppColors.correct500, AppColors.correct500, AppColors.white),
      OptionState.wrong => (AppColors.wrong500, AppColors.wrong500, AppColors.white),
      OptionState.muted => (AppColors.ink300, null, AppColors.ink400),
    };

    final spoken = switch (s) {
      OptionState.correct => 'Correct answer',
      OptionState.wrong => 'Your answer, incorrect',
      _ => null,
    };

    final wide = MediaQuery.sizeOf(context).width >= 640;

    Widget? markerChild;
    if (widget.marker != null) {
      // The letter badge pops as it is chosen and again as it is marked.
      markerChild = Pulse(
        trigger: s,
        when: (state) => state == OptionState.selected || state == OptionState.correct || state == OptionState.wrong,
        peak: 1.22,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          curve: Motion.standard,
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: mBg,
            border: Border.all(color: mBorder, width: 2),
          ),
          child: switch (s) {
            OptionState.correct => QuizPathIcon('m5 10 3.5 3.5L15 7', size: 16, strokeWidth: 2.5, color: mFg),
            OptionState.wrong => QuizPathIcon('m5 5 10 10M15 5 5 15', size: 14, strokeWidth: 2.5, color: mFg),
            _ => Text(widget.marker!, style: AppText.body(size: 14, weight: FontWeight.w700, color: mFg)),
          },
        ),
      );
    }

    final box = AnimatedContainer(
      duration: Motion.of(context, Motion.fast),
      curve: Motion.standard,
      width: double.infinity,
      padding: EdgeInsets.all(wide ? 16 : 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.xl2),
        border: Border.all(color: border, width: 2),
        boxShadow: ring,
      ),
      child: Row(
        children: [
          if (markerChild != null) ...[ExcludeSemantics(child: markerChild), const SizedBox(width: 12)],
          Expanded(
            child: Text(
              widget.label,
              style: AppText.body(size: AppText.base, weight: FontWeight.w600, color: AppColors.ink800),
            ),
          ),
        ],
      ),
    );

    final enabled = !widget.disabled;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: s == OptionState.selected,
      label: spoken == null ? widget.label : '${widget.label}. $spoken',
      excludeSemantics: true,
      onTap: enabled ? widget.onSelect : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTap: enabled ? widget.onSelect : null,
        child: PressScale(
          down: _down,
          scale: 0.97,
          child: AnimatedOpacity(
            opacity: s == OptionState.muted ? 0.6 : 1,
            duration: Motion.of(context, Motion.fast),
            curve: Motion.standard,
            // Right gets one small bounce, wrong a shake: felt, not just seen.
            child: Pulse(
              trigger: s,
              when: (state) => state == OptionState.correct,
              peak: 1.04,
              duration: Motion.enter,
              child: Shake(active: s == OptionState.wrong, child: box),
            ),
          ),
        ),
      ),
    );
  }
}

/// The answer list for every option-based type - MCQ, true/false and image
/// identification. `pair` lays out two big tiles side by side (true/false).
///
/// Which option is right is passed in only AFTER grading; before that this
/// widget genuinely does not know.
class QuizOptionList extends StatelessWidget {
  const QuizOptionList({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.correctIds,
    this.disabled = false,
    this.pair = false,
  });

  final List<QuestionOption> options;
  final int? value;
  final ValueChanged<int> onChanged;

  /// Set once the server has graded. Until then, null.
  final List<int>? correctIds;
  final bool disabled;
  final bool pair;

  static const _markers = ['A', 'B', 'C', 'D', 'E', 'F'];

  OptionState _stateFor(int id) {
    final ids = correctIds;
    if (ids == null) return value == id ? OptionState.selected : OptionState.idle;
    if (ids.contains(id)) return OptionState.correct;
    if (value == id) return OptionState.wrong;
    return OptionState.muted;
  }

  @override
  Widget build(BuildContext context) {
    final revealed = correctIds != null;

    // The answers arrive one after another, a beat apart. They can be tapped
    // from the first frame: the entrance moves them, it does not hold them.
    final buttons = [
      for (var i = 0; i < options.length; i++)
        Entrance(
          key: ValueKey('o-${options[i].id}'),
          style: EntranceStyle.rise,
          delay: Motion.stagger * (i + 1),
          duration: Motion.pop,
          child: QuizOptionButton(
            label: options[i].body,
            marker: pair ? null : (i < _markers.length ? _markers[i] : '${i + 1}'),
            state: _stateFor(options[i].id),
            disabled: disabled || revealed,
            onSelect: () => onChanged(options[i].id),
          ),
        ),
    ];

    if (pair) {
      final rows = <Widget>[];
      for (var i = 0; i < buttons.length; i += 2) {
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buttons[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < buttons.length ? buttons[i + 1] : const SizedBox()),
            ],
          ),
        ));
      }
      return Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[if (i > 0) const SizedBox(height: 12), rows[i]],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[if (i > 0) const SizedBox(height: 10), buttons[i]],
      ],
    );
  }
}
