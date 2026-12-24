import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'journey_art.dart';

/// One milestone on the map: the numbered disc, and the name tag beside it -
/// the port of JourneyNode.vue.
///
/// Three states, three treatments, and none of them is green:
///
///   done     solid purple, gold tick    a place they have been
///   current  accent pink, glow, ripples and a turning ring  the one thing to tap
///   locked   flat grey, padlock         visible, but plainly not yet
///
/// A level already reached wears a gold NEW badge while new questions wait on
/// it. The ladder has no top, so no rung is dressed as the last one. The state
/// is never colour alone: the tick, the padlock and the tag say it too.
///
/// The widget is [JourneyNode.width] wide and [disc] tall, with the disc at one
/// end and the tag at the other, so the whole thing - tag included, as on the
/// web where the tag sits inside the button - is the tap target. Use
/// [discOffset] to land the DISC, not the pair, on the road.
class JourneyNode extends StatefulWidget {
  const JourneyNode({
    super.key,
    required this.level,
    required this.tagOnLeft,
    required this.time,
    required this.onOpen,
    this.justOpened = false,
  });

  final JourneyLevel level;

  /// Which side of the path the name tag hangs on.
  final bool tagOnLeft;
  final ValueListenable<double> time;
  final VoidCallback onOpen;

  /// The walk has just reached this one: it springs open.
  final bool justOpened;

  static const double disc = 64;
  static const double tagWidth = 136; // w-[8.5rem]
  static const double gap = 10; // mr/ml-2.5
  static const double width = disc + gap + tagWidth;

  /// Distance from the widget's left edge to the disc's centre.
  static double discOffset(bool tagOnLeft) => tagOnLeft ? width - disc / 2 : disc / 2;

  @override
  State<JourneyNode> createState() => _JourneyNodeState();
}

class _JourneyNodeState extends State<JourneyNode> {
  /// One beat of the current level's glow; a ripple leaves every half beat.
  static const _rippleSeconds = 2.2;

  /// How far past the disc a ripple travels before it has faded.
  static const _rippleReach = JourneyNode.disc * 0.35;

  bool _down = false;

  JourneyLevel get level => widget.level;

  String get _stateLabel {
    final state = switch (level.state) {
      'done' => 'completed',
      'current' => 'you are here',
      _ => 'locked, ${fmtNum(level.xpToUnlock)} XP to go',
    };
    return level.newQuestions > 0 ? '$state, ${level.newQuestions} new questions' : state;
  }

  static Widget _pill(String label, Color fill, Color text, {Widget? icon}) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: fill, borderRadius: AppRadii.pillBorder),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon, const SizedBox(width: 4)],
            Flexible(
              child: Text(label, style: AppText.body(size: AppText.xs, weight: FontWeight.w800, color: text, height: 1.3)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isCurrent = level.state == 'current';

    final (Color fill, Color text, Color ring) = switch (level.state) {
      'done' => (AppColors.brand600, AppColors.white, AppColors.white.withValues(alpha: 0.8)),
      'current' => (AppColors.pink500, AppColors.white, AppColors.white),
      // ink-400, not ink-300: on the teal land a paler grey loses its edge.
      _ => (AppColors.ink400, AppColors.white, AppColors.white.withValues(alpha: 0.9)),
    };

    Widget discFace = Container(
      width: JourneyNode.disc,
      height: JourneyNode.disc,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        boxShadow: [
          BoxShadow(color: ring, spreadRadius: 4), // ring-4
          ...AppShadows.lift,
        ],
      ),
      child: ClipOval(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Two washes turn a flat circle into a ball - light top-right,
            // shade bottom-left, the same sun as every tree on the screen.
            Positioned(top: -12, right: -8, child: _blob(AppColors.white.withValues(alpha: 0.3))),
            Positioned(bottom: -16, left: -12, child: _blob(AppColors.brand900.withValues(alpha: 0.25))),
            Positioned(
              left: 8,
              right: 8,
              top: 4,
              height: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.3),
                  borderRadius: const BorderRadius.all(Radius.elliptical(24, 7)),
                ),
              ),
            ),
            Text('${level.number}', style: AppText.display(size: 24, color: text, height: 1)),
          ],
        ),
      ),
    );

    // The current disc breathes - the one thing on the screen to tap.
    if (isCurrent) {
      discFace = RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: widget.time,
          child: RepaintBoundary(child: discFace),
          builder: (_, t, child) => Transform.scale(scale: 1 + 0.07 * pingPong(loopAt(t, 2.6)), child: child),
        ),
      );
    }

    if (widget.justOpened) {
      discFace = Entrance(
        duration: Motion.slow,
        curve: Curves.linear,
        builder: (t, child) => Transform.scale(
          scale: keyframes(t, const [0, 0.45, 0.7, 1], const [0.6, 1.35, 0.94, 1], Curves.easeOut),
          child: child,
        ),
        child: discFace,
      );
    }

    final discStack = SizedBox(
      width: JourneyNode.disc,
      height: JourneyNode.disc,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // A soft glow breathing behind the current disc - "this one".
          if (isCurrent)
            Positioned(
              left: -22,
              top: -22,
              right: -22,
              bottom: -22,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: widget.time,
                    builder: (_, t, _) {
                      // Frozen under reduced motion: a steady, gentle halo.
                      final k = t == 0 ? 0.5 : pingPong(loopAt(t, _rippleSeconds));
                      return Transform.scale(
                        scale: 0.9 + 0.15 * k,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.accent300.withValues(alpha: 0.55 + 0.3 * k),
                                AppColors.pink300.withValues(alpha: 0.35 + 0.25 * k),
                                AppColors.pink300.withValues(alpha: 0),
                              ],
                              stops: const [0.35, 0.6, 1],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

          // Two ripples leaving the disc half a beat apart, so the "here"
          // signal never blinks off. Painted, not built: nothing rebuilds per
          // frame, and the tap target never grows.
          if (isCurrent)
            Positioned(
              left: -_rippleReach,
              top: -_rippleReach,
              right: -_rippleReach,
              bottom: -_rippleReach,
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: _RipplePainter(widget.time))),
              ),
            ),

          // A dashed ring turning slowly round the disc - the one thing on the
          // map that is always moving, so the eye finds it first. Painted once;
          // only its angle changes.
          if (isCurrent)
            Positioned(
              left: -8,
              top: -8,
              right: -8,
              bottom: -8,
              // A boundary each side of the turn: the ring is painted once, and
              // turning it never repaints the node around it.
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: widget.time,
                    child: const RepaintBoundary(child: CustomPaint(painter: _OrbitPainter())),
                    builder: (_, t, child) => Transform.rotate(angle: loopAt(t, 12) * 2 * math.pi, child: child),
                  ),
                ),
              ),
            ),

          // The shadow the disc casts on the ground, down-left of it.
          Positioned(
            bottom: -6,
            left: JourneyNode.disc / 2 - 56 * 0.55,
            width: 56,
            height: 12,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.brand900.withValues(alpha: 0.3),
                  borderRadius: const BorderRadius.all(Radius.elliptical(28, 6)),
                ),
              ),
            ),
          ),

          PressScale(down: _down, scale: 0.94, child: discFace),

          // Status pip: gold tick for cleared, grey padlock for locked. It pops
          // when the state turns - the tick landing as the pin walks past.
          Positioned(
            right: -4,
            bottom: -2,
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.enter),
              reverseDuration: Motion.of(context, Motion.fast),
              switchInCurve: Motion.bounce,
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
              child: isCurrent
                  ? const SizedBox.shrink(key: ValueKey('current'))
                  : Container(
                      key: ValueKey(level.state),
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: level.state == 'done' ? AppColors.accent400 : AppColors.ink400,
                        border: Border.all(color: AppColors.white, width: 2),
                      ),
                      child: SvgPicture.string(
                        level.state == 'done' ? _tick : _padlock,
                        width: 14,
                        height: 14,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );

    final tag = Container(
      width: JourneyNode.tagWidth,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.6)),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Level ${level.number}',
                  maxLines: 1,
                  softWrap: false,
                  style: AppText.display(size: 14, color: AppColors.ink900, height: 1.25),
                ),
              ),
              if (level.state == 'done') _ClearedStars(time: widget.time),
            ],
          ),
          // A long title shrinks a little rather than losing its end.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              level.title ?? '${fmtNum(level.xpRequired)} XP',
              maxLines: 1,
              style: AppText.body(size: AppText.xs, weight: FontWeight.w700, color: AppColors.ink500, height: 1.35),
            ),
          ),
          // What the rung costs - the answer to "why is that grey".
          if (level.state == 'locked' && level.xpToUnlock > 0)
            _pill('⚡ ${fmtNum(level.xpToUnlock)} XP to go', AppColors.accent300.withValues(alpha: 0.5), AppColors.ink800),
          // New questions on a level already reached: the reason to come back.
          if (level.newQuestions > 0)
            _pill(
              '${level.newQuestions} new',
              AppColors.accent400,
              AppColors.ink900,
              icon: const UiIcon('new-questions', size: 16, fallback: Emoji('🆕', size: 9)),
            ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: 'Level ${level.number}${level.title != null ? ', ${level.title}' : ''}, $_stateLabel',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onOpen,
        child: ExcludeSemantics(
          child: SizedBox(
            width: JourneyNode.width,
            height: JourneyNode.disc,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: -20,
                  bottom: -20,
                  left: widget.tagOnLeft ? 0 : JourneyNode.disc + JourneyNode.gap,
                  width: JourneyNode.tagWidth,
                  child: Align(alignment: Alignment.center, child: tag),
                ),
                Positioned(
                  top: 0,
                  left: widget.tagOnLeft ? JourneyNode.tagWidth + JourneyNode.gap : 0,
                  child: discStack,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A soft blurred blob, done as a radial fade rather than a blur filter.
  Widget _blob(Color c) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [c, c, c.withValues(alpha: 0)], stops: const [0, 0.55, 1]),
        ),
      );

  static final _tick = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="none">'
      '<path d="m4 10.5 4 4 8-9" stroke="${hex(AppColors.ink900)}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  static final _padlock = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="none">'
      '<path d="M6.5 9V7a3.5 3.5 0 1 1 7 0v2M5.5 9h9v7h-9z" stroke="#ffffff" stroke-width="2" stroke-linejoin="round"/></svg>';
}

/// The current level's two ripples: pink discs growing from the disc's own
/// size to 1.7x, fading as they go. Nothing at all on a frozen clock.
class _RipplePainter extends CustomPainter {
  _RipplePainter(this.time) : super(repaint: time);
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    if (t == 0) return;
    final paint = Paint();
    for (final delay in const [0.0, _JourneyNodeState._rippleSeconds / 2]) {
      final p = Curves.easeOut.transform(loopAt(t, _JourneyNodeState._rippleSeconds, delay));
      paint.color = AppColors.pink400.withValues(alpha: 0.6 * (1 - p));
      canvas.drawCircle(size.center(Offset.zero), JourneyNode.disc / 2 * (1 + 0.7 * p), paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.time != time;
}

/// The current level's dashed ring: white, 3px, sixteen dashes.
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();

  static const _dashes = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 1.5);
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => false;
}

/// Three gold stars on every cleared milestone's tag, each twinkling on its own
/// beat. They pop in the moment a level turns "done", including mid-walk as the
/// pin passes it. Still, and fully shown, under reduced motion.
class _ClearedStars extends StatelessWidget {
  const _ClearedStars({required this.time});
  final ValueListenable<double> time;

  /// The middle star is a size up and lifted, like a crown of three.
  static const _stars = [
    (size: 14.0, turn: -12 * math.pi / 180, lift: 0.0, pop: 250, twinkle: 0.6),
    (size: 16.0, turn: 0.0, lift: -2.0, pop: 340, twinkle: 1.5),
    (size: 14.0, turn: 12 * math.pi / 180, lift: 0.0, pop: 430, twinkle: 2.4),
  ];

  static const _popMs = 450;

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final total = _stars.last.pop + _popMs;

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: Duration(milliseconds: total),
        builder: (_, popped, _) => ValueListenableBuilder<double>(
          valueListenable: time,
          builder: (_, t, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in _stars)
                Transform.translate(
                  offset: Offset(0, s.lift),
                  child: Transform.rotate(
                    angle: s.turn,
                    child: Transform.scale(
                      scale: _pop((popped * total - s.pop) / _popMs) * _twinkle(t, s.twinkle),
                      child: SvgPicture.string(_star, width: s.size, height: s.size),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static double _pop(double p) => keyframes(p, const [0, 0.7, 1], const [0, 1.35, 1], Curves.easeOut);

  static double _twinkle(double t, double delay) =>
      t <= delay ? 1 : keyframes(loopAt(t, 3.2, delay), const [0, 0.78, 0.86, 0.92, 1], const [1, 1, 0.8, 1.3, 1], Curves.easeInOut);

  static final _star = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<path d="M12 2.5l2.9 6 6.6.8-4.9 4.6 1.3 6.5L12 17.2l-5.9 3.2 1.3-6.5-4.9-4.6 6.6-.8z" '
      'fill="${hex(AppColors.accent400)}" stroke="${hex(AppColors.accent600)}" stroke-width="1.5" stroke-linejoin="round"/></svg>';
}
