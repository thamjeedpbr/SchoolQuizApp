import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import 'journey_art.dart';

/// One milestone on the map: the numbered disc, and the name tag beside it -
/// the port of JourneyNode.vue.
///
/// Three states, three treatments, and none of them is green:
///
///   done     solid purple, gold tick    a place they have been
///   current  accent pink, pinging ring  the one thing to tap
///   locked   flat grey, padlock         visible, but plainly not yet
///
/// The last rung, once reached, turns gold and wears a crown. The state is
/// never colour alone: the tick, the padlock and the tag say it too.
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
    required this.isFinal,
    required this.time,
    required this.onOpen,
    this.occupied = false,
    this.justOpened = false,
  });

  final JourneyLevel level;

  /// Which side of the path the name tag hangs on.
  final bool tagOnLeft;
  final bool isFinal;
  final ValueListenable<double> time;
  final VoidCallback onOpen;

  /// The child's pin is standing here, where the crown would be.
  final bool occupied;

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
  bool _down = false;

  JourneyLevel get level => widget.level;

  String get _stateLabel => switch (level.state) {
        'done' => 'completed',
        'current' => 'you are here',
        _ => 'locked, ${fmtNum(level.pointsToUnlock)} points to go',
      };

  @override
  Widget build(BuildContext context) {
    final isCurrent = level.state == 'current';
    final goldFinal = widget.isFinal && level.state != 'locked';

    final (Color? fill, Color text, Color ring) = goldFinal
        ? (null, AppColors.ink900, AppColors.white)
        : switch (level.state) {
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
        gradient: goldFinal ? AppGradients.warm : null,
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
      discFace = ValueListenableBuilder<double>(
        valueListenable: widget.time,
        child: RepaintBoundary(child: discFace),
        builder: (_, t, child) => Transform.scale(scale: 1 + 0.07 * pingPong(loopAt(t, 2.6)), child: child),
      );
    }

    if (widget.justOpened) {
      discFace = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        child: discFace,
        builder: (_, t, child) => Transform.scale(
          scale: keyframes(t, const [0, 0.45, 0.7, 1], const [0.6, 1.35, 0.94, 1], Curves.easeOut),
          child: child,
        ),
      );
    }

    final discStack = SizedBox(
      width: JourneyNode.disc,
      height: JourneyNode.disc,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The crown sits above the last disc, never over its number.
          if (widget.isFinal && !widget.occupied)
            const Positioned(
              top: -28,
              left: 0,
              right: 0,
              child: Center(
                child: Text(
                  '👑',
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.2,
                    shadows: [Shadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 2)],
                  ),
                ),
              ),
            ),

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
                      final k = t == 0 ? 0.5 : pingPong(loopAt(t, 2.6));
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

          // The ping is a sibling of the disc, so the tap target never grows.
          if (isCurrent)
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: widget.time,
                builder: (_, t, _) {
                  final p = const Cubic(0, 0, 0.2, 1).transform(loopAt(t, 1));
                  return Opacity(
                    opacity: t == 0 ? 0 : (1 - p),
                    child: Transform.scale(
                      scale: 1 + p,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.pink400.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  );
                },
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

          AnimatedScale(
            scale: _down ? 0.95 : 1,
            duration: const Duration(milliseconds: 200),
            child: discFace,
          ),

          // Status pip: gold tick for cleared, grey padlock for locked.
          if (!isCurrent)
            Positioned(
              right: -4,
              bottom: -2,
              child: Container(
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
          Text('Level ${level.number}', style: AppText.display(size: 14, color: AppColors.ink900, height: 1.25)),
          Text(
            level.title ?? '${fmtNum(level.pointsRequired)} points',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(size: 11.2, weight: FontWeight.w700, color: AppColors.ink500, height: 1.35),
          ),
          // What the rung costs - the answer to "why is that grey".
          if (level.state == 'locked' && level.pointsToUnlock > 0)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.accent300.withValues(alpha: 0.5),
                borderRadius: AppRadii.pillBorder,
              ),
              child: Text(
                '⭐ ${fmtNum(level.pointsToUnlock)} points to go',
                style: AppText.body(size: 9.6, weight: FontWeight.w800, color: AppColors.accent600, height: 1.3),
              ),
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
