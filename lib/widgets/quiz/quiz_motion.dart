// Shared bits for the quiz widgets: the `animate-pop-in` and `animate-shake`
// utilities from main.css, keyframe helpers, and an SVG icon for paths drawn
// on a viewBox other than 24.

import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// `cubic-bezier(0.34, 1.56, 0.64, 1)` - the bouncy landing used throughout.
const bounceOut = Cubic(0.34, 1.56, 0.64, 1);

/// `cubic-bezier(0.22, 0.61, 0.36, 1)` - the star burst's flight.
const flyOut = Cubic(0.22, 0.61, 0.36, 1);

/// Tailwind's default transition curve, `cubic-bezier(0.4, 0, 0.2, 1)`.
const twEase = Cubic(0.4, 0, 0.2, 1);

/// Tailwind's default transition duration.
const twDuration = Duration(milliseconds: 150);

/// Whether the system asked for less motion.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [d], or nothing under reduced motion - the web collapses every transition
/// to ~0ms there.
Duration motionDuration(BuildContext context, Duration d) => reduceMotion(context) ? Duration.zero : d;

/// Progress through a window of a longer timeline: 0 before [start], 1 after
/// [end], eased in between.
double segment(double t, double start, double end, [Curve curve = Curves.linear]) {
  if (t <= start) return 0;
  if (t >= end) return 1;
  return curve.transform((t - start) / (end - start));
}

double lerp(double a, double b, double t) => a + (b - a) * t;

double deg(double d) => d * math.pi / 180;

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

/// `animate-pop-in`: 0.28s, scale 0.94 -> 1, up 6px, fading in. Plays once on
/// mount; give it a new key to replay.
class PopIn extends StatefulWidget {
  const PopIn({super.key, required this.child});
  final Widget child;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (reduceMotion(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = bounceOut.transform(_c.value);
        return Opacity(
          // The keyframe's timing function eases opacity too.
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - v)),
            child: Transform.scale(scale: 0.94 + 0.06 * v, child: child),
          ),
        );
      },
    );
  }
}

/// `slot-in` (QuizCheckpoint): 0.35s through [bounceOut], scale 0.3 -> 1 and
/// fading in, starting after [delay]. Plays once on mount; under reduced
/// motion it shows its final frame.
class SlotIn extends StatefulWidget {
  const SlotIn({super.key, this.delay = Duration.zero, required this.child});
  final Duration delay;
  final Widget child;

  @override
  State<SlotIn> createState() => _SlotInState();
}

class _SlotInState extends State<SlotIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = bounceOut.transform(_c.value);
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(scale: lerp(0.3, 1, v), child: child),
        );
      },
    );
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));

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
