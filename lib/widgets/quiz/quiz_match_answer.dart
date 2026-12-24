// Port of QuizMatchAnswer.vue.

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/models.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../ui/sticky_header.dart';
import 'quiz_match_guide.dart';
import 'quiz_motion.dart';

/// Match the following by drag and drop: the longer side is a column of
/// full-width cards, the shorter side is a tray of small answers dragged onto
/// them - whichever side of the question that happens to be.
///
/// Tapping does the same job (an answer then a card, or a card then an answer),
/// for a child who finds dragging fiddly and for screen readers.
///
/// Whatever is dragged, the answer is a map of left index to right index -
/// exactly what `POST /answers` wants: `{pairs: {"0": 2, "1": 0}}`.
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

typedef _Item = ({int id, String body});

class _QuizMatchAnswerState extends State<QuizMatchAnswer> {
  static const _guideKey = 'sq.match_guide_seen';

  /// Shown by itself until the child has matched something once.
  bool _guideOpen = false;

  /// Tapped and waiting for its other half. Only ever one of the two.
  int? _heldChip;
  int? _aimedCard;

  EdgeDraggingAutoScroller? _scroller;

  bool get _revealed => widget.correctPairs != null;
  bool get _locked => widget.disabled || _revealed;

  List<_Item> get _left => [for (final (i, body) in widget.payload.left.indexed) (id: i, body: body)];
  List<_Item> get _right => [for (final r in widget.payload.right) (id: r.index, body: r.body)];

  static int _length(List<_Item> items) => items.fold(0, (sum, item) => sum + item.body.length);

  /// The left side is the shorter one, so it is what gets dragged.
  bool get _flipped => _length(_left) < _length(_right);
  List<_Item> get _cards => _flipped ? _right : _left;
  List<_Item> get _chips => _flipped ? _left : _right;

  /// `{card: chip}`, whichever way round the pairs have them.
  Map<int, int> _byCard(Map<String, int> pairs) => {
        for (final e in pairs.entries)
          if (int.tryParse(e.key) case final left?) _flipped ? e.value : left: _flipped ? left : e.value,
      };

  Map<int, int> get _placed => _byCard(widget.value);

  String _chipBody(int? id) => _chips.where((c) => c.id == id).firstOrNull?.body ?? '';

  @override
  void initState() {
    super.initState();
    if (!_locked) _offerGuide();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollable = Scrollable.maybeOf(context);
    _scroller?.stopAutoScroll();
    _scroller = scrollable == null ? null : EdgeDraggingAutoScroller(scrollable, velocityScalar: 30);
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  Future<void> _offerGuide() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted && !_locked && widget.value.isEmpty && prefs.getBool(_guideKey) != true) {
      setState(() => _guideOpen = true);
    }
  }

  void _closeGuide() {
    if (!_guideOpen) return;
    setState(() => _guideOpen = false);
    SharedPreferences.getInstance().then((prefs) => prefs.setBool(_guideKey, true));
  }

  void _save(Map<int, int> next) {
    _closeGuide();
    setState(() => _heldChip = _aimedCard = null);
    widget.onChanged({
      for (final e in next.entries) _flipped ? '${e.value}' : '${e.key}': _flipped ? e.key : e.value,
    });
  }

  /// A chip sits on one card and a card holds one chip: whatever was there goes
  /// back to the tray.
  void _place(int chip, int card) {
    if (_locked) return;
    _save(_placed
      ..removeWhere((_, c) => c == chip)
      ..[card] = chip);
  }

  void _takeOff(int chip) {
    if (_locked) return;
    _save(_placed..removeWhere((_, c) => c == chip));
  }

  void _tapChip(int chip) {
    if (_locked) return;
    if (_aimedCard case final card?) {
      _place(chip, card);
    } else {
      setState(() => _heldChip = _heldChip == chip ? null : chip);
    }
  }

  void _tapCard(int card) {
    if (_locked) return;
    if (_heldChip case final chip?) {
      _place(chip, card);
    } else {
      setState(() => _aimedCard = _aimedCard == card ? null : card);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, card) in _cards.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          _card(i, card),
        ],
      ],
    );
    if (_revealed) return cards;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_guideOpen) ...[QuizMatchGuide(onClose: _closeGuide), const SizedBox(height: 12)],
        // Sticky, so the answers stay in reach while the cards scroll under them.
        StickyHeader(
          header: ColoredBox(
            color: AppColors.white,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_instruction(), const SizedBox(height: 4), _tray()],
              ),
            ),
          ),
          body: cards,
        ),
      ],
    );
  }

  Widget _instruction() {
    return Row(
      children: [
        Expanded(
          child: Text(
            _heldChip != null
                ? 'Now tap the box it belongs to.'
                : _aimedCard != null
                    ? 'Now tap its answer.'
                    : 'Drag each answer to its box, or tap them one after the other.',
            style: AppText.body(size: AppText.sm, color: AppColors.ink500),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Show me how',
          excludeSemantics: true,
          onTap: _toggleGuide,
          child: InkResponse(
            key: const ValueKey('match-guide-button'),
            radius: 22,
            onTap: _toggleGuide,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.brand600),
                  child: Text('i', style: AppText.display(size: AppText.base, color: AppColors.white)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _toggleGuide() => _guideOpen ? _closeGuide() : setState(() => _guideOpen = true);

  Widget _tray() {
    final used = _placed.values.toSet();
    final tray = _chips.where((c) => !used.contains(c.id)).toList();

    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(AppRadii.xl2)),
      child: tray.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'All placed. Check your answer.',
                style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink500),
              ),
            )
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final chip in tray) _draggable(chip, placed: false)],
            ),
    );
  }

  Widget _draggable(_Item chip, {required bool placed}) {
    void onTap() => placed ? _takeOff(chip.id) : _tapChip(chip.id);
    final held = _heldChip == chip.id;
    final face = _ChipFace(chip.body, filled: placed || held, removable: placed);

    return Semantics(
      button: true,
      enabled: !_locked,
      selected: held,
      label: placed ? 'Remove ${chip.body}' : chip.body,
      excludeSemantics: true,
      onTap: _locked ? null : onTap,
      child: Draggable<int>(
        key: ValueKey('chip-${chip.id}'),
        data: chip.id,
        maxSimultaneousDrags: _locked ? 0 : 1,
        // The answer sits above the finger, where the child can see it.
        dragAnchorStrategy: (_, _, _) => const Offset(40, 52),
        feedback: Material(
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
            child: _ChipFace(chip.body, filled: true),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: face),
        // Near the top or bottom edge the page moves, so any card can be reached.
        onDragUpdate: (d) => _scroller?.startAutoScrollIfNecessary(
          Rect.fromCenter(center: d.globalPosition, width: 60, height: 120),
        ),
        onDragEnd: (_) => _scroller?.stopAutoScroll(),
        onDraggableCanceled: (_, _) {
          if (placed) _takeOff(chip.id);
        },
        child: GestureDetector(onTap: _locked ? null : onTap, child: face),
      ),
    );
  }

  Widget _card(int position, _Item card) {
    final chip = _placed[card.id];
    final right = _revealed ? _byCard(widget.correctPairs!)[card.id] : null;
    final bool? verdict = _revealed ? chip == right : null;

    return DragTarget<int>(
      key: ValueKey('card-${card.id}'),
      onWillAcceptWithDetails: (_) => !_locked,
      onAcceptWithDetails: (d) => _place(d.data, card.id),
      builder: (context, over, _) {
        final targeted = !_locked && (over.isNotEmpty || _aimedCard == card.id);
        final (Color border, Color fill) = switch (verdict) {
          true => (AppColors.correct500, AppColors.correct50),
          false => (AppColors.wrong500, AppColors.wrong50),
          null => targeted ? (AppColors.brand500, AppColors.brand50) : (AppColors.ink200, AppColors.white),
        };

        return Shake(
          active: verdict == false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _locked ? null : () => _tapCard(card.id),
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              curve: Motion.standard,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadii.xl2),
                border: Border.all(color: border, width: 2),
                boxShadow: targeted ? const [BoxShadow(color: AppColors.brand200, spreadRadius: 2)] : null,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.ink100),
                      child: Text(
                        '${position + 1}',
                        style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          button: !_locked,
                          selected: _aimedCard == card.id,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              card.body,
                              style: AppText.body(size: AppText.base, weight: FontWeight.w600, color: AppColors.ink800),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (verdict != null) ...[
                          _graded(_chipBody(chip), verdict),
                          if (!verdict)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Right answer: ${_chipBody(right)}',
                                style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink800),
                              ),
                            ),
                        ] else if (chip != null)
                          _draggable((id: chip, body: _chipBody(chip)), placed: true)
                        else
                          _emptySlot(targeted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _emptySlot(bool targeted) {
    return DashedBox(
      color: targeted ? AppColors.brand500 : AppColors.ink300,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        child: Text(
          'Drop the answer here',
          style: AppText.body(size: AppText.sm, color: targeted ? AppColors.brand700 : AppColors.ink400),
        ),
      ),
    );
  }

  Widget _graded(String body, bool correct) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: (correct ? AppColors.correct500 : AppColors.wrong500).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadii.xl2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(body, style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.ink900)),
          ),
          const SizedBox(width: 8),
          Text(
            correct ? '✓' : '✕',
            semanticsLabel: correct ? 'Correct' : 'Your answer, incorrect',
            style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.ink900),
          ),
        ],
      ),
    );
  }
}

/// How one answer looks, in the tray, on a card and under the finger.
class _ChipFace extends StatelessWidget {
  const _ChipFace(this.body, {required this.filled, this.removable = false});
  final String body;
  final bool filled;
  final bool removable;

  @override
  Widget build(BuildContext context) {
    final style = AppText.body(
      size: AppText.base,
      weight: FontWeight.w700,
      color: filled ? AppColors.white : AppColors.ink800,
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: filled ? AppColors.brand600 : AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.xl2),
        border: Border.all(color: filled ? AppColors.brand600 : AppColors.brand300, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(body, style: style)),
          if (removable) ...[const SizedBox(width: 12), Text('✕', style: style)],
        ],
      ),
    );
  }
}
