// Port of QuizStarBurst.vue.

import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'quiz_motion.dart';

/// The reward for a right answer: stars burst out across the whole screen,
/// then sweep up to the points pill in the header, which counts up as they
/// land.
///
/// Place it as a full-screen layer over the page. It ignores pointers
/// throughout - decoration, never a gate. Call `play()` through a
/// `GlobalKey<QuizStarBurstState>`.
class QuizStarBurst extends StatefulWidget {
  const QuizStarBurst({super.key, this.points = 0});
  final int points;

  @override
  State<QuizStarBurst> createState() => QuizStarBurstState();
}

class _Star {
  const _Star(this.x, this.y, this.delayMs, this.size, this.color);
  final double x; // percent of width
  final double y; // percent of height
  final int delayMs;
  final double size;
  final Color color;
}

class QuizStarBurstState extends State<QuizStarBurst> with SingleTickerProviderStateMixin {
  static const _totalMs = 1600;

  /// Where the stars fly to: the points pill in the header (percent).
  static const _target = Offset(88, 6);

  /// Fixed offsets rather than random ones, so the burst looks the same every
  /// time and never throws every star into one corner.
  static final _stars = List.generate(14, (i) {
    final angle = (i / 14) * math.pi * 2;
    final spread = 26 + (i % 3) * 9.0;
    return _Star(
      50 + math.cos(angle) * spread,
      52 + math.sin(angle) * spread * 0.75,
      (i % 5) * 60,
      const [20.0, 28.0, 24.0][i % 3],
      const [AppColors.accent400, AppColors.pink400, AppColors.brand400][i % 3],
    );
  });

  static const _starPath = 'M12 2l2.9 6.3 6.9.9-5.1 4.7 1.3 6.8L12 17.4 6 20.7l1.3-6.8L2.2 9.2l6.9-.9L12 2Z';

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _playing = false);
    });

  bool _playing = false;

  void play() {
    if (!mounted || Motion.reduced(context)) return;
    setState(() => _playing = true);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// `star-fly`, 1.4s: pop out, spin, then sweep to the target and fade.
  static (Offset, double, double, double) _fly(double t, Offset to) {
    if (t <= 0) return (Offset.zero, 0.2, 0, 0);
    if (t < 0.18) {
      final k = Motion.out.transform(t / 0.18);
      return (Offset.zero, lerp(0.2, 1.15, k), lerp(0, 40, k), k);
    }
    if (t < 0.4) {
      final k = Motion.out.transform((t - 0.18) / 0.22);
      return (Offset.zero, lerp(1.15, 1, k), lerp(40, 80, k), 1);
    }
    final k = Motion.out.transform(((t - 0.4) / 0.6).clamp(0.0, 1.0));
    return (to * k, lerp(1, 0.3, k), lerp(80, 320, k), 1 - k);
  }

  @override
  Widget build(BuildContext context) {
    if (!_playing) return const SizedBox.shrink();

    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;

          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final ms = _c.value * _totalMs;

              // A single soft flash, 0.6s.
              final f = (ms / 600).clamp(0.0, 1.0);
              final flash = f < 0.25 ? Curves.easeOut.transform(f / 0.25) : 1 - Curves.easeOut.transform((f - 0.25) / 0.75);

              // `rise`, 1.3s: the number that was earned.
              final r = (ms / 1300).clamp(0.0, 1.0);
              final double riseY, riseScale, riseOpacity;
              if (r < 0.25) {
                final k = Motion.out.transform(r / 0.25);
                riseY = lerp(0, -20, k);
                riseScale = lerp(0.6, 1.15, k);
                riseOpacity = k;
              } else {
                final k = Motion.out.transform((r - 0.25) / 0.75);
                riseY = lerp(-20, -90, k);
                riseScale = lerp(1.15, 1, k);
                riseOpacity = 1 - k;
              }

              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: ColoredBox(color: AppColors.accent400.withValues(alpha: 0.15 * flash.clamp(0.0, 1.0))),
                  ),
                  for (final s in _stars)
                    Builder(builder: (_) {
                      final t = ((ms - s.delayMs) / 1400).clamp(-1.0, 1.0);
                      final to = Offset((_target.dx - s.x) / 100 * w, (_target.dy - s.y) / 100 * h);
                      final (offset, scale, rot, opacity) = _fly(t, to);
                      return Positioned(
                        left: s.x / 100 * w,
                        top: s.y / 100 * h,
                        child: Opacity(
                          opacity: opacity.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: offset,
                            child: Transform.rotate(
                              angle: deg(rot),
                              child: Transform.scale(
                                scale: scale,
                                child: SvgPicture.string(
                                  '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path d="$_starPath" fill="${svgHex(s.color)}"/></svg>',
                                  width: s.size,
                                  height: s.size,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  if (widget.points > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: h / 2,
                      child: Opacity(
                        opacity: riseOpacity.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, riseY),
                          child: Transform.scale(
                            scale: riseScale,
                            child: Text(
                              '+${widget.points}',
                              textAlign: TextAlign.center,
                              style: AppText.display(size: AppText.xl4, color: AppColors.accent500).copyWith(
                                shadows: const [Shadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 2)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}
