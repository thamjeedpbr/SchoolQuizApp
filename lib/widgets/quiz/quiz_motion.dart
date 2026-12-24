// Shared bits for the quiz widgets: the `animate-shake` utility from main.css
// and an SVG icon for paths drawn on a viewBox other than 24. Durations,
// curves and entrances come from theme/motion.dart.

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/motion.dart';

export '../../theme/motion.dart';

/// A colour as `#rrggbb`, for inline SVG.
String svgHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A stroked SVG path on any square viewBox, coloured by the surrounding
/// IconTheme unless told otherwise.
class QuizPathIcon extends StatelessWidget {
  const QuizPathIcon(this.d, {super.key, this.viewBox = 20, this.size = 16, this.color, this.strokeWidth = 2});
  final String d;
  final double viewBox;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFF000000);
    final v = viewBox % 1 == 0 ? viewBox.toInt().toString() : '$viewBox';
    final svg = '<svg viewBox="0 0 $v $v" fill="none" xmlns="http://www.w3.org/2000/svg">'
        '<path d="$d" stroke="${svgHex(c)}" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round"/></svg>';
    return ExcludeSemantics(child: SvgPicture.string(svg, width: size, height: size));
  }
}

/// `animate-shake`: 0.4s, a small side-to-side wobble, played when [active]
/// turns true.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400)); // the keyframe's own length

  @override
  void initState() {
    super.initState();
    if (widget.active) WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _play();
  }

  void _play() {
    if (!mounted || reduceMotion(context)) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// The keyframes: 10%/90% -2px, 30%/70% +4px, 50% -4px.
  static double _x(double t) {
    const stops = [0.0, 0.1, 0.3, 0.5, 0.7, 0.9, 1.0];
    const values = [0.0, -2.0, 4.0, -4.0, 4.0, -2.0, 0.0];
    for (var i = 1; i < stops.length; i++) {
      if (t <= stops[i]) {
        final k = Curves.ease.transform((t - stops[i - 1]) / (stops[i] - stops[i - 1]));
        return lerp(values[i - 1], values[i], k);
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.translate(offset: Offset(_x(_c.value), 0), child: child),
    );
  }
}
