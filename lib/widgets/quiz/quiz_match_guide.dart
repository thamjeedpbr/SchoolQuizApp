// Port of QuizMatchGuide.vue.

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// How "match the following" works, shown rather than told: a finger carries an
/// answer into its box, over and over, until the child has seen enough.
///
/// The sum in it is made up, so it can never give away the real question.
class QuizMatchGuide extends StatefulWidget {
  const QuizMatchGuide({super.key, required this.onClose});
  final VoidCallback onClose;

  @override
  State<QuizMatchGuide> createState() => _QuizMatchGuideState();
}

class _QuizMatchGuideState extends State<QuizMatchGuide> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Without motion: the finished picture, answer in its box.
    if (reduceMotion(context)) {
      _loop.value = 0.8;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accent300.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppRadii.xl2),
      ),
      child: Column(
        children: [
          Text(
            'Drag the answer into its box',
            textAlign: TextAlign.center,
            style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.ink900),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: SizedBox(
              width: 240,
              height: 124,
              child: AnimatedBuilder(animation: _loop, builder: (_, _) => _scene(_loop.value)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'You can also tap the answer, then tap the box.',
            textAlign: TextAlign.center,
            style: AppText.body(size: AppText.sm, color: AppColors.ink700),
          ),
          const SizedBox(height: 12),
          UiButton(label: 'Got it', size: UiButtonSize.sm, onPressed: widget.onClose),
        ],
      ),
    );
  }

  Widget _scene(double t) {
    final carry = segment(t, 0.25, 0.6, Curves.easeInOut);
    final gone = t > 0.9;
    final hand = segment(t, 0, 0.15) * (1 - segment(t, 0.62, 0.74));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 52,
          child: Container(
            padding: const EdgeInsets.only(left: 16),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadii.xl2),
              border: Border.all(color: AppColors.ink200, width: 2),
            ),
            child: _text('5 + 2', AppColors.ink800),
          ),
        ),
        const Positioned(
          left: 148,
          top: 8,
          width: 80,
          height: 36,
          child: DashedBox(color: AppColors.brand300, radius: 12, child: SizedBox.expand()),
        ),
        Positioned(left: 120, top: 76, child: _chip('9', filled: false)),
        Positioned(
          left: lerp(24, 148, carry),
          top: lerp(76, 8, carry),
          child: Opacity(
            opacity: gone ? 1 - segment(t, 0.9, 0.97) : 1,
            child: _chip('7', filled: true),
          ),
        ),
        Positioned(
          left: lerp(24, 148, carry) + 44,
          top: lerp(76, 8, carry) + 20 + 12 * (1 - hand),
          child: Opacity(opacity: hand, child: const Emoji('👆', size: 24)),
        ),
      ],
    );
  }

  Widget _chip(String label, {required bool filled}) {
    return Container(
      width: 80,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AppColors.brand600 : AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: filled ? AppColors.brand600 : AppColors.brand200, width: 2),
      ),
      child: _text(label, filled ? AppColors.white : AppColors.ink800),
    );
  }

  Widget _text(String text, Color color) =>
      Text(text, style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: color));
}

/// A rounded dashed outline: "something goes here".
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.color, required this.child, this.radius = AppRadii.xl2});
  final Color color;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DashPainter(color, radius), child: child);
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.radius);
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(radius)));

    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 10) {
        canvas.drawPath(metric.extractPath(at, at + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color || old.radius != radius;
}
