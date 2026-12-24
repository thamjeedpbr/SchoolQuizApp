// The app's one set of motion: every duration, curve and timeline helper, and
// the three small widgets nearly every animation is built from. A screen that
// needs a number for "how long" or "which curve" takes it from here.
//
// Rules the whole app keeps:
//  - transform and opacity only, so a cheap phone never repaints to animate;
//  - reduced motion ([Motion.reduced]) shows the final state at once;
//  - motion is decoration: it never delays a tap or changes what a tap does.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

abstract final class Motion {
  // --- How long -------------------------------------------------------------

  /// A finger going down: must feel instant.
  static const press = Duration(milliseconds: 90);

  /// Colour and state changes (Tailwind's default transition).
  static const fast = Duration(milliseconds: 150);

  /// A press letting go, a tab changing, a small move.
  static const base = Duration(milliseconds: 220);

  /// Something popping into place (`animate-pop-in`).
  static const pop = Duration(milliseconds: 280);

  /// A larger arrival: a sheet, a card, a star slotting in.
  static const enter = Duration(milliseconds: 360);

  /// A scripted moment: a spring, a bar filling, a scroll to a place.
  static const slow = Duration(milliseconds: 700);

  /// The beat between items arriving one after another.
  static const stagger = Duration(milliseconds: 45);

  // --- Which curve ----------------------------------------------------------

  /// Tailwind's default, `cubic-bezier(.4, 0, .2, 1)`: state changes.
  static const standard = Cubic(0.4, 0, 0.2, 1);

  /// The bouncy landing, `cubic-bezier(.34, 1.56, .64, 1)`: rewards and pops.
  static const bounce = Cubic(0.34, 1.56, 0.64, 1);

  /// A soft stop, `cubic-bezier(.22, .61, .36, 1)`: things arriving or flying.
  static const out = Cubic(0.22, 0.61, 0.36, 1);

  /// Leaving: quick away, no bounce.
  static const exit = Cubic(0.4, 0, 1, 1);

  // --- Reduced motion -------------------------------------------------------

  /// Whether the phone asked for less motion.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or nothing under reduced motion.
  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}

/// Whether the system asked for less motion.
bool reduceMotion(BuildContext context) => Motion.reduced(context);

/// [d], or nothing under reduced motion.
Duration motionDuration(BuildContext context, Duration d) => Motion.of(context, d);

// ---------------------------------------------------------------------------
// Timeline helpers - CSS keyframes, evaluated against a clock.
// ---------------------------------------------------------------------------

/// Progress through a window of a longer timeline: 0 before [start], 1 after
/// [end], eased in between.
double segment(double t, double start, double end, [Curve curve = Curves.linear]) {
  if (t <= start) return 0;
  if (t >= end) return 1;
  return curve.transform((t - start) / (end - start));
}

double lerp(double a, double b, double t) => a + (b - a) * t;

double deg(double d) => d * math.pi / 180;

/// Progress 0..1 through a looping animation of [period] seconds at time [t].
/// [delay] is the CSS `animation-delay` (negative starts part-way through).
double loopAt(double t, double period, [double delay = 0]) => ((t - delay) % period) / period;

/// A keyframed value: [stops] are 0..1 offsets, [values] what to hold there,
/// and [curve] the timing function applied per segment, as CSS does.
double keyframes(double p, List<double> stops, List<double> values, [Curve curve = Curves.linear]) {
  if (p <= stops.first) return values.first;
  for (var i = 1; i < stops.length; i++) {
    if (p <= stops[i]) {
      final span = stops[i] - stops[i - 1];
      final local = span <= 0 ? 1.0 : (p - stops[i - 1]) / span;
      return values[i - 1] + (values[i] - values[i - 1]) * curve.transform(local.clamp(0.0, 1.0));
    }
  }
  return values.last;
}

/// `ease-in-out` back and forth: 0 at the ends, 1 at the middle.
double pingPong(double p) => keyframes(p, const [0, 0.5, 1], const [0, 1, 0], Curves.easeInOut);

// ---------------------------------------------------------------------------
// Entrance - something arriving, once.
// ---------------------------------------------------------------------------

enum EntranceStyle {
  /// `animate-pop-in`: scale .94 -> 1, up 6px, fading in.
  pop,

  /// A star dropping into its slot: scale .3 -> 1, fading in.
  slot,

  /// A block sliding up 14px into place, no bounce.
  rise,
}

/// Plays once on mount, after [delay]; give it a new key to replay. Under
/// reduced motion it is simply there. The delay is part of the one controller,
/// so no timer is ever left pending.
///
/// [builder] replaces the style's own look: it gets the eased progress (which
/// overshoots 1 on a bouncy [curve]) and the child.
class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    this.style = EntranceStyle.pop,
    this.delay = Duration.zero,
    this.duration,
    this.curve,
    this.builder,
    required this.child,
  });

  final EntranceStyle style;
  final Duration delay;
  final Duration? duration;
  final Curve? curve;
  final Widget Function(double k, Widget child)? builder;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final Duration _play = widget.duration ??
      switch (widget.style) {
        EntranceStyle.pop => Motion.pop,
        EntranceStyle.slot || EntranceStyle.rise => Motion.enter,
      };
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.delay + _play);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _styled(double k, Widget child) {
    final opacity = k.clamp(0.0, 1.0);
    return switch (widget.style) {
      EntranceStyle.pop => Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - k)),
            child: Transform.scale(scale: 0.94 + 0.06 * k, child: child),
          ),
        ),
      EntranceStyle.slot => Opacity(opacity: opacity, child: Transform.scale(scale: lerp(0.3, 1, k), child: child)),
      EntranceStyle.rise => Opacity(
          opacity: opacity,
          child: Transform.translate(offset: Offset(0, 14 * (1 - k)), child: child),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final curve = widget.curve ?? (widget.style == EntranceStyle.rise ? Motion.out : Motion.bounce);
    final total = _c.duration!.inMicroseconds;
    final start = total == 0 ? 0.0 : widget.delay.inMicroseconds / total;

    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        // The same wrappers at rest as in motion, so the child keeps its state.
        final k = segment(_c.value, start, 1, curve);
        return (widget.builder ?? _styled)(k, child!);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Pulse - one small bump when something changes.
// ---------------------------------------------------------------------------

/// Bumps its child to [peak] and back each time [trigger] changes to a value
/// [when] accepts. Never on mount, and never under reduced motion.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.trigger, this.when, this.peak = 1.15, this.duration = Motion.pop, required this.child});

  final Object? trigger;
  final bool Function(Object? value)? when;
  final double peak;
  final Duration duration;
  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (widget.trigger == old.trigger || !(widget.when?.call(widget.trigger) ?? true)) return;
    if (!Motion.reduced(context)) _c.forward(from: 0);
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
      builder: (_, child) => Transform.scale(
        scale: keyframes(_c.value, const [0, 0.4, 1], [1, widget.peak, 1], Curves.easeOut),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PressScale - how every tappable thing answers a finger.
// ---------------------------------------------------------------------------

/// Shrinks at once while [down], and springs back on release. Visual only:
/// the gesture belongs to whoever owns [down].
class PressScale extends StatelessWidget {
  const PressScale({super.key, required this.down, this.scale = 0.96, required this.child});

  final bool down;
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: down ? scale : 1,
      duration: Motion.of(context, down ? Motion.press : Motion.base),
      curve: down ? Motion.standard : Motion.bounce,
      child: child,
    );
  }
}
