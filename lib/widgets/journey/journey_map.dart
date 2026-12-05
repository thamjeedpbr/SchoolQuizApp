import 'dart:math' as math;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import 'journey_art.dart';
import 'journey_node.dart';
import 'journey_scenery.dart';

/// The level ladder drawn as a road winding down through a world - the port of
/// JourneyMap.vue.
///
/// Down, not up: level 1 is at the top under the START flag, the castle is at
/// the bottom, and the page scrolls the way progress runs.
///
/// The geometry is computed, never measured. Every node sits at
///
///     x = CENTRE + AMPLITUDE * sin(i * PI / 2 + PI / 4)   y = PAD_TOP + i * ROW
///
/// in a 320-unit-wide space, stretched to the column's width; the road is the
/// cubic through those points with vertical tangents at each one. The
/// quarter-turn phase keeps every node off dead centre, so its tag always has
/// the wider half of the column to hang in.
class JourneyMap extends StatefulWidget {
  const JourneyMap({super.key, required this.levels, required this.onSelect});

  final List<JourneyLevel> levels;
  final ValueChanged<JourneyLevel> onSelect;

  /// Viewbox units across. Node x positions are a fraction of this.
  static const double w = 320;
  static const double centre = w / 2;
  static const double amplitude = 68;

  /// Vertical pitch between levels - room for a 64px disc and a tag.
  static const double row = 132;
  static const double padTop = 96;

  /// Room under the last milestone for the castle and its ribbon.
  static const double padBottom = 205;

  static double heightFor(int count) => padTop + math.max(0, count - 1) * row + padBottom;

  /// Where the child is standing, or the first rung when nobody is "current".
  static int currentIndex(List<JourneyLevel> levels) {
    final found = levels.indexWhere((l) => l.state == 'current');
    return found == -1 ? 0 : found;
  }

  /// The y of the current milestone's centre, from the top of the map.
  static double currentY(List<JourneyLevel> levels) => padTop + currentIndex(levels) * row;

  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap> with SingleTickerProviderStateMixin {
  /// One clock for every animation on the map, in seconds.
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion freezes all of it, as main.css does on the web.
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce && _ticker.isActive) {
      _ticker.stop();
      _time.value = 0;
    } else if (!reduce && !_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final levels = widget.levels;
    final height = JourneyMap.heightFor(levels.length);

    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final sx = width / JourneyMap.w;

      // Points in viewBox x units and pixel y.
      final points = [
        for (var i = 0; i < levels.length; i++)
          Offset(
            JourneyMap.centre + JourneyMap.amplitude * math.sin(i * math.pi / 2 + math.pi / 4),
            JourneyMap.padTop + i * JourneyMap.row,
          ),
      ];
      final current = JourneyMap.currentIndex(levels);

      return DecoratedBox(
        decoration: BoxDecoration(
          // gradient-cool is the sky: illustration, not chrome.
          gradient: AppGradients.cool,
          borderRadius: AppRadii.cardBorder,
          boxShadow: AppShadows.lift,
        ),
        child: ClipRRect(
          borderRadius: AppRadii.cardBorder,
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: JourneyScenery(
                    width: width,
                    height: height,
                    row: JourneyMap.row,
                    padTop: JourneyMap.padTop,
                    time: _time,
                  ),
                ),

                // The road, painted once.
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _RoadPainter(points: points, current: current, sx: sx),
                      ),
                    ),
                  ),
                ),

                // Light coming off the road already walked.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _MotePainter(motes: _motes(points, current, sx), time: _time),
                    ),
                  ),
                ),

                if (points.isNotEmpty) _start(points.first.dx * sx),

                for (final sign in _signs(points)) _sign(sign, width),

                for (var i = 0; i < points.length; i++) _node(levels[i], points[i], sx, i == points.length - 1),

                if (points.isNotEmpty) _castle(points.last.dx * sx, height),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _node(JourneyLevel level, Offset point, double sx, bool isFinal) {
    // The tag hangs on the INSIDE - towards the middle, where there is room.
    final tagOnLeft = point.dx > JourneyMap.centre;
    final x = point.dx * sx;

    return Positioned(
      left: x - JourneyNode.discOffset(tagOnLeft),
      top: point.dy - JourneyNode.disc / 2,
      child: JourneyNode(
        level: level,
        tagOnLeft: tagOnLeft,
        isFinal: isFinal,
        time: _time,
        onOpen: () => widget.onSelect(level),
      ),
    );
  }

  /// START, above the first milestone. The flag waves; the pill does not.
  Widget _start(double x) {
    return Positioned(
      left: x - 100,
      width: 200,
      top: JourneyMap.padTop - 56,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.accent400,
                borderRadius: AppRadii.pillBorder,
                border: Border.all(color: AppColors.white.withValues(alpha: 0.7), width: 2),
                boxShadow: AppShadows.lift,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: _time,
                    child: const Text('🚩', style: TextStyle(fontSize: 12, height: 1.3)),
                    builder: (_, t, child) => Transform.rotate(
                      angle: (-12 + 24 * pingPong(loopAt(t, 2.4))) * math.pi / 180,
                      alignment: Alignment.bottomLeft,
                      child: child,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('START', style: AppText.display(size: 12, color: AppColors.ink900, height: 1.3)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The two encouragements, a third and two-thirds of the way down, on the
  /// side the road is leaning away from.
  List<({String text, double top, bool left})> _signs(List<Offset> points) {
    final n = widget.levels.length;
    if (n < 4) return const [];

    final out = <({String text, double top, bool left})>[];
    for (final sign in [('You can do it! 💪', (n * 0.34).floor()), ('Keep going! ✨', (n * 0.72).floor())]) {
      if (sign.$2 + 1 >= points.length) continue;
      final from = points[sign.$2];
      final to = points[sign.$2 + 1];

      // Decided by BOTH neighbours: whichever reaches further from centre is
      // the one to avoid.
      final furthest = (from.dx - JourneyMap.centre).abs() >= (to.dx - JourneyMap.centre).abs() ? from.dx : to.dx;

      out.add((text: sign.$1, top: (from.dy + to.dy) / 2, left: furthest > JourneyMap.centre));
    }
    return out;
  }

  Widget _sign(({String text, double top, bool left}) sign, double width) {
    final inset = width * 0.03;
    final body = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppShadows.card,
      ),
      child: Text(
        sign.text,
        textAlign: TextAlign.center,
        softWrap: false,
        style: AppText.display(size: 11.2, color: AppColors.brand700, height: 1.3),
      ),
    );

    return Positioned(
      top: sign.top - 40,
      height: 80,
      left: sign.left ? inset : null,
      right: sign.left ? null : inset,
      child: IgnorePointer(child: ExcludeSemantics(child: Center(child: body))),
    );
  }

  /// The castle under the last milestone: what the whole road is for.
  Widget _castle(double x, double height) {
    const sparks = [(-34.0, 4.0, 0.0), (30.0, -6.0, 1.3), (-6.0, -18.0, 2.6)];
    const castleW = 80.0;
    const castleH = castleW * 74 / 88;

    return Positioned(
      left: x - 100,
      width: 200,
      top: height - JourneyMap.padBottom + 60,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: _time,
                    child: RepaintBoundary(
                      child: SvgPicture.string(JourneyArt.castle, width: castleW, height: castleH),
                    ),
                    builder: (_, t, child) =>
                        Transform.translate(offset: Offset(0, -5 * pingPong(loopAt(t, 5))), child: child),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: AppGradients.warm,
                      borderRadius: AppRadii.pillBorder,
                      border: Border.all(color: AppColors.white.withValues(alpha: 0.7), width: 2),
                      boxShadow: AppShadows.lift,
                    ),
                    child: Text(
                      'FINAL CHALLENGE',
                      softWrap: false,
                      style: AppText.display(size: 12, color: AppColors.ink900, height: 1.3),
                    ),
                  ),
                ],
              ),
              // Three sparks, offset so they never flash together.
              for (final s in sparks)
                Positioned(
                  left: 100 + s.$1,
                  top: s.$2,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _time,
                    child: const Text('✨', style: TextStyle(fontSize: 14, height: 1.4)),
                    builder: (_, t, child) {
                      final k = pingPong(loopAt(t, 3.4, s.$3));
                      return Opacity(
                        opacity: 0.2 + 0.8 * k,
                        child: Transform.scale(scale: 0.7 + 0.45 * k, child: child),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Motes sampled along the walked road - a point every third of a row - so
  /// they sit ON the gold. Only the walked part: the sparkle is the reward.
  List<_Mote> _motes(List<Offset> points, int current, double sx) {
    if (current < 1 || points.length < 2) return const [];
    final out = <_Mote>[];

    for (var i = 0; i < current; i++) {
      final from = points[i];
      final to = points[i + 1];
      for (final t in const [0.3, 0.62]) {
        // The road's cubic at t; both control points sit under/over their
        // node, so x is the two node x values blended by the Bezier basis.
        final u = 1 - t;
        final x = u * u * u * from.dx + 3 * u * u * t * from.dx + 3 * u * t * t * to.dx + t * t * t * to.dx;
        out.add(_Mote(x: x * sx, y: from.dy + (to.dy - from.dy) * t, delay: (out.length % 4) * 1.1));
      }
    }
    return out;
  }
}

class _Mote {
  const _Mote({required this.x, required this.y, required this.delay});
  final double x;
  final double y;
  final double delay;
}

class _MotePainter extends CustomPainter {
  _MotePainter({required this.motes, required this.time}) : super(repaint: time);
  final List<_Mote> motes;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    if (t == 0) return; // frozen under reduced motion: nothing drifting

    final paint = Paint();
    for (final m in motes) {
      final p = loopAt(t, 4.5, m.delay);
      final e = Curves.easeOut.transform(p);
      final o = keyframes(p, const [0, 0.4, 1], const [0, 0.9, 0], Curves.easeOut);
      if (o <= 0) continue;
      paint.color = AppColors.white.withValues(alpha: o);
      canvas.drawCircle(Offset(m.x, m.y + 3 - 18 * e), 3 * (0.4 + 0.6 * e), paint);
    }
  }

  @override
  bool shouldRepaint(_MotePainter old) => old.motes != motes;
}

/// Five strokes make a road rather than a line, widest first: the shadow it
/// casts, a kerb, the surface, the walked stretch in gold, and centre dots.
class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.points, required this.current, required this.sx});
  final List<Offset> points;
  final int current;
  final double sx;

  Path? _road(int from, int to) {
    if (to - from < 1) return null;
    final path = Path()..moveTo(points[from].dx * sx, points[from].dy);
    for (var i = from + 1; i <= to; i++) {
      final a = points[i - 1];
      final b = points[i];
      path.cubicTo(
        a.dx * sx,
        a.dy + JourneyMap.row / 2,
        b.dx * sx,
        b.dy - JourneyMap.row / 2,
        b.dx * sx,
        b.dy,
      );
    }
    return path;
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  /// `stroke-dasharray="1 13"` with round caps - a dot every 14px.
  void _dots(Canvas canvas, Path path, Color color) {
    final paint = _stroke(color, 3);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 1, metric.length)), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final whole = _road(0, points.length - 1);
    if (whole == null) return;
    final walked = _road(0, current);

    canvas
      ..drawPath(whole.shift(Offset(-2 * sx, 3)), _stroke(AppColors.brand900.withValues(alpha: 0.22), 30))
      ..drawPath(whole, _stroke(AppColors.brand900.withValues(alpha: 0.2), 28))
      ..drawPath(whole, _stroke(AppColors.white.withValues(alpha: 0.7), 23));

    // The stretch already walked, in gold: legible from across a room.
    if (walked != null) {
      canvas
        ..drawPath(walked, _stroke(AppColors.accent600.withValues(alpha: 0.55), 27))
        ..drawPath(walked, _stroke(AppColors.accent300, 23));
      _dots(canvas, walked, AppColors.accent500.withValues(alpha: 0.55));
    }

    _dots(canvas, whole, AppColors.ink400.withValues(alpha: 0.55));
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.points != points || old.current != current || old.sx != sx;
}
