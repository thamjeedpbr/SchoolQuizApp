// Port of QuizLevelUp.vue.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/sound.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// The one celebration that owns the whole screen: a level finished.
///
/// "Level 1 complete", the old badge steps aside, the new one arrives, and the
/// child taps on into Level 2. A null [reached] still plays - just "Level up!"
/// without the numbers.
///
/// Mount it only while open (the screen fades it in and out); it plays the
/// fanfare and the animation on mount. With reduced motion it shows its final
/// frame: the new level, its title and the button.
class QuizLevelUp extends StatefulWidget {
  const QuizLevelUp({super.key, required this.reached, required this.onClose});
  final LevelRef? reached;
  final VoidCallback onClose;

  @override
  State<QuizLevelUp> createState() => _QuizLevelUpState();
}

class _Confetti {
  const _Confetti(this.left, this.delayMs, this.durationMs, this.drift, this.round, this.color);
  final double left; // fraction of width
  final int delayMs;
  final int durationMs;
  final double drift; // fraction of width
  final bool round;
  final Color color;
}

class _QuizLevelUpState extends State<QuizLevelUp> with TickerProviderStateMixin {
  /// Long enough for the confetti's two falls; the stage is done by 2.6s.
  static const _totalMs = 10000;

  late final AnimationController _stage = AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs));
  late final AnimationController _rays = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  static final _sparks = List.generate(12, (i) {
    final a = (i / 12) * math.pi * 2;
    return Offset(math.cos(a) * 120, math.sin(a) * 120);
  });

  bool _still = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<Sound>().levelUp();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = reduceMotion(context);
    if (_still) {
      _stage.value = 1;
      _rays.stop();
    } else if (_stage.status == AnimationStatus.dismissed) {
      _stage.forward();
      _rays.repeat();
    }
  }

  @override
  void dispose() {
    _stage.dispose();
    _rays.dispose();
    super.dispose();
  }

  /// The level just finished. Never below 1.
  int? get _finished => widget.reached == null ? null : math.max(1, widget.reached!.number - 1);

  @override
  Widget build(BuildContext context) {
    final level = widget.reached;
    final finished = _finished;
    final size = MediaQuery.sizeOf(context);

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: level != null && finished != null
          ? 'Level $finished complete. You are now on level ${level.number}.'
          : 'Level up!',
      child: Container(
        decoration: const BoxDecoration(gradient: AppGradients.primary),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            // Slow-turning rays behind everything.
            Center(
              child: OverflowBox(
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                child: RotationTransition(
                  turns: _rays,
                  child: SizedBox.square(
                    dimension: math.max(size.width, size.height) * 1.8,
                    child: const CustomPaint(painter: CelebrationRays()),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _stage,
              builder: (context, _) => _buildStage(context, _stage.value * _totalMs, size, level, finished),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStage(BuildContext context, double ms, Size screen, LevelRef? level, int? finished) {
    // 0 - 1.9s: the finished level pops in, gets its tick, then steps aside.
    final o = (ms / 1900).clamp(0.0, 1.0);
    double oldScale, oldOpacity, oldX = 0, oldRot = 0;
    if (o < 0.2) {
      final k = bounceOut.transform(o / 0.2);
      oldScale = lerp(0.2, 1.08, k);
      oldOpacity = k.clamp(0.0, 1.0);
    } else if (o < 0.28) {
      oldScale = lerp(1.08, 1, bounceOut.transform((o - 0.2) / 0.08));
      oldOpacity = 1;
    } else if (o < 0.7) {
      oldScale = 1;
      oldOpacity = 1;
    } else {
      final k = bounceOut.transform((o - 0.7) / 0.3);
      oldScale = lerp(1, 0.5, k);
      oldOpacity = (1 - k).clamp(0.0, 1.0);
      oldX = lerp(0, -0.7 * screen.width, k);
      oldRot = lerp(0, -30, k);
    }
    final tickScale = bounceOut.transform(segment(ms, 600, 1000));

    // 1.5s on: the new level zooms in from the right and lands with a bounce.
    final nRaw = segment(ms, 1500, 2200);
    final n = bounceOut.transform(nRaw);
    final newX = lerp(0.6 * screen.width, 0, n);
    final newScale = lerp(0.4, 1, n);
    final newRot = lerp(30, 0, n);

    // 2s: sparks thrown out from the new badge.
    // `ease-out` applies per keyframe segment: 0-10% grows in place, 10-100%
    // flies out, shrinking and fading.
    final sp = segment(ms, 2000, 2800);
    final double spOffset, spScale, spOpacity;
    if (sp < 0.1) {
      final k = Curves.easeOut.transform(sp / 0.1);
      spOffset = 0;
      spScale = lerp(0.4, 1, k);
      spOpacity = k;
    } else {
      final k = Curves.easeOut.transform((sp - 0.1) / 0.9);
      spOffset = k;
      spScale = 1 - k;
      spOpacity = 1 - k;
    }

    // Headlines: "complete" first (1.6s), then "welcome" (from 1.7s).
    final lo = segment(ms, 0, 1600);
    double lineOldY, lineOldOpacity;
    if (lo < 0.2) {
      final k = Curves.ease.transform(lo / 0.2);
      lineOldY = lerp(12, 0, k);
      lineOldOpacity = k;
    } else if (lo < 0.8) {
      lineOldY = 0;
      lineOldOpacity = 1;
    } else {
      final k = Curves.ease.transform((lo - 0.8) / 0.2);
      lineOldY = lerp(0, -12, k);
      lineOldOpacity = 1 - k;
    }
    final ln = segment(ms, 1700, 2200, Curves.easeOut);
    final cta = segment(ms, 2200, 2600, Curves.easeOut);

    return Stack(
      fit: StackFit.expand,
      children: [
        CelebrationConfetti(ms: ms, screen: screen),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The stage.
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: 160,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            if (finished != null && oldOpacity > 0)
                              Opacity(
                                opacity: oldOpacity,
                                child: Transform.translate(
                                  offset: Offset(oldX, 0),
                                  child: Transform.rotate(
                                    angle: deg(oldRot),
                                    child: Transform.scale(
                                      scale: oldScale,
                                      child: Container(
                                        width: 160,
                                        height: 160,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.brand700,
                                          border: Border.all(color: AppColors.white.withValues(alpha: 0.7), width: 4),
                                          boxShadow: AppShadows.lift,
                                        ),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text('$finished', style: AppText.display(size: 60, color: AppColors.white, height: 1)),
                                            const SizedBox(height: 4),
                                            Transform.scale(
                                              scale: tickScale,
                                              child: Container(
                                                width: 36,
                                                height: 36,
                                                alignment: Alignment.center,
                                                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.accent400),
                                                child: Text('✓', style: AppText.display(size: AppText.xl, color: AppColors.brand900, height: 1)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Opacity(
                              opacity: n.clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(newX, 0),
                                child: Transform.rotate(
                                  angle: deg(newRot),
                                  child: Transform.scale(
                                    scale: newScale,
                                    child: Container(
                                      width: 160,
                                      height: 160,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppColors.white,
                                        border: Border.all(color: AppColors.accent400, width: 6),
                                        boxShadow: AppShadows.lift,
                                      ),
                                      child: Text(
                                        level != null ? '${level.number}' : '★',
                                        style: AppText.display(size: 72, color: AppColors.brand600, height: 1),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (sp > 0 && sp < 1)
                              for (final s in _sparks)
                                Transform.translate(
                                  offset: s * spOffset,
                                  child: Opacity(
                                    opacity: spOpacity.clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: spScale,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.accent300),
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Two headlines in one place.
                    SizedBox(
                      height: 96,
                      width: double.infinity,
                      child: Stack(
                        children: [
                          if (finished != null && lineOldOpacity > 0)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              child: ExcludeSemantics(
                                child: Opacity(
                                  opacity: lineOldOpacity,
                                  child: Transform.translate(
                                    offset: Offset(0, lineOldY),
                                    child: Text(
                                      'Level $finished complete!',
                                      textAlign: TextAlign.center,
                                      style: AppText.display(size: AppText.xl3, color: AppColors.white).copyWith(shadows: _shadow),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            child: Opacity(
                              opacity: ln,
                              child: Transform.translate(
                                offset: Offset(0, lerp(16, 0, ln)),
                                child: Column(
                                  children: [
                                    Semantics(
                                      header: true,
                                      child: Text(
                                        level != null ? 'Welcome to Level ${level.number}!' : 'Level up!',
                                        textAlign: TextAlign.center,
                                        style: AppText.display(size: AppText.xl3, color: AppColors.white).copyWith(shadows: _shadow),
                                      ),
                                    ),
                                    if (level?.title != null && level!.title!.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        level.title!,
                                        textAlign: TextAlign.center,
                                        style: AppText.body(size: AppText.lg, weight: FontWeight.w700, color: AppColors.accent300),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // White, not pink: a pink button on the pink end of the gradient vanishes.
                    IgnorePointer(
                      ignoring: cta < 0.5,
                      child: Opacity(
                        opacity: cta,
                        child: Transform.translate(
                          offset: Offset(0, lerp(16, 0, cta)),
                          child: UiButton(
                            label: level != null ? 'On to Level ${level.number}' : 'Keep going',
                            variant: UiButtonVariant.white,
                            size: UiButtonSize.lg,
                            block: true,
                            onPressed: widget.onClose,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static const _shadow = [Shadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 2)];
}

/// `repeating-conic-gradient`: 10° of soft yellow, 14° clear, all the way round.
class CelebrationRays extends CustomPainter {
  const CelebrationRays();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final paint = Paint()..color = AppColors.accent300.withValues(alpha: 0.22);
    final rect = Rect.fromCircle(center: center, radius: radius);

    for (var a = 0.0; a < 360; a += 24) {
      canvas.drawArc(rect, deg(a - 90), deg(10), true, paint);
    }
  }

  @override
  bool shouldRepaint(CelebrationRays oldDelegate) => false;
}

/// The shower behind both celebrations: falls from above the screen, twice,
/// then holds. [ms] is the celebration's own clock.
class CelebrationConfetti extends StatelessWidget {
  const CelebrationConfetti({super.key, required this.ms, required this.screen});
  final double ms;
  final Size screen;

  static final _confetti = List.generate(28, (i) {
    return _Confetti(
      ((i * 37) % 100) / 100,
      900 + (i % 7) * 140,
      (2600 + (i % 4) * 450),
      ((i % 5) - 2) * 0.06,
      i % 3 == 0,
      const [AppColors.accent400, AppColors.pink400, AppColors.brand200, AppColors.accent300][i % 4],
    );
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final c in _confetti)
          Builder(builder: (_) {
            final local = ms - c.delayMs;
            double p;
            if (local <= 0) {
              p = 0;
            } else if (local >= c.durationMs * 2) {
              p = 1;
            } else {
              p = (local % c.durationMs) / c.durationMs;
            }
            return Positioned(
              left: c.left * screen.width,
              top: -24,
              child: Opacity(
                opacity: lerp(1, 0.9, p),
                child: Transform.translate(
                  offset: Offset(c.drift * screen.width * p, screen.height * 1.1 * p),
                  child: Transform.rotate(
                    angle: deg(540 * p),
                    child: Container(
                      width: c.round ? 10 : 8,
                      height: c.round ? 10 : 14,
                      decoration: BoxDecoration(
                        color: c.color,
                        shape: c.round ? BoxShape.circle : BoxShape.rectangle,
                        borderRadius: c.round ? null : BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
