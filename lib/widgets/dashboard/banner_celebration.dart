import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';

/// What plays when a child taps a banner with a tap animation
/// (`AppBannerCelebration.vue`): for Republic Day, petals in the three colours
/// falling behind a turning 24-spoke wheel and a greeting.
///
/// Decoration, never a gate: it ignores touches, and the page the banner opens
/// is already there underneath. The API only names the animation
/// (`App\Enums\BannerAnimation` there); how it looks is decided here.
///
/// Plays nothing for a name this version does not know, or with animations off.
void playBannerCelebration(BuildContext context, String? name) {
  if (name != 'republic_day' || Motion.reduced(context)) return;

  // The root overlay outlives the home screen the tap is about to leave.
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => RepublicDayCelebration(
      onDone: () {
        entry.remove();
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class RepublicDayCelebration extends StatefulWidget {
  const RepublicDayCelebration({super.key, required this.onDone});
  final VoidCallback onDone;

  static const duration = Duration(milliseconds: 2600);

  @override
  State<RepublicDayCelebration> createState() => _RepublicDayCelebrationState();
}

class _RepublicDayCelebrationState extends State<RepublicDayCelebration> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: RepublicDayCelebration.duration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    })
    ..forward();

  late final _opacity = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 14),
    TweenSequenceItem(tween: ConstantTween(1), weight: 68),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 18),
  ]).animate(_controller);

  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.06), weight: 14),
    TweenSequenceItem(tween: Tween(begin: 1.06, end: 1), weight: 8),
    TweenSequenceItem(tween: ConstantTween(1), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0.95), weight: 18),
  ]).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _PetalPainter(_controller)),
            Align(
              alignment: const Alignment(0, -0.35),
              child: FadeTransition(
                opacity: _opacity,
                child: ScaleTransition(
                  scale: _scale,
                  child: Container(
                    width: 256,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: AppRadii.cardBorder,
                      boxShadow: AppShadows.lift,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RotationTransition(
                          turns: Tween(begin: 0.0, end: 0.5).animate(_controller),
                          child: const CustomPaint(size: Size.square(80), painter: _WheelPainter()),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Happy Republic Day!',
                          textAlign: TextAlign.center,
                          style: AppText.display(size: AppText.xl2, color: AppColors.ink900, height: 1.25)
                              .copyWith(decoration: TextDecoration.none),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fixed, not random, so it looks the same every time.
class _PetalPainter extends CustomPainter {
  _PetalPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;

  static const _colours = [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)];

  @override
  void paint(Canvas canvas, Size size) {
    final now = animation.value * RepublicDayCelebration.duration.inMilliseconds;

    for (var i = 0; i < 36; i++) {
      final t = (now - (i * 7) % 12 * 70) / 1750;
      if (t <= 0 || t >= 1) continue;

      final side = 10.0 + (i % 4) * 4;
      final opacity = t < 0.1 ? t / 0.1 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
      final petal = Path()
        ..moveTo(-side / 2, side / 2)
        ..quadraticBezierTo(-side / 2, -side / 2, side / 2, -side / 2)
        ..quadraticBezierTo(side / 2, side / 2, -side / 2, side / 2);

      canvas
        ..save()
        ..translate(
          (i * 37) % 100 / 100 * size.width + ((i % 5) - 2) * 0.05 * size.width * t,
          -0.05 * size.height + 1.12 * size.height * Curves.easeIn.transform(t),
        )
        ..rotate((i.isOdd ? 1 : -1) * (4 + (i % 3) * 2) * t)
        ..drawPath(petal.shift(const Offset(0, 1)), Paint()..color = const Color(0xFF000000).withValues(alpha: 0.2 * opacity))
        ..drawPath(petal, Paint()..color = _colours[i % 3].withValues(alpha: opacity))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter old) => false;
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter();

  static const _navy = Color(0xFF000080);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 100;
    final line = Paint()
      ..color = _navy
      ..style = PaintingStyle.stroke;

    canvas
      ..translate(size.width / 2, size.height / 2)
      ..drawCircle(Offset.zero, 44 * unit, line..strokeWidth = 5 * unit)
      ..drawCircle(Offset.zero, 7 * unit, Paint()..color = _navy);

    line.strokeWidth = 2 * unit;
    for (var i = 0; i < 24; i++) {
      canvas
        ..drawLine(Offset(0, -7 * unit), Offset(0, -42 * unit), line)
        ..rotate(math.pi / 12);
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) => false;
}
