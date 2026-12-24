import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'journey_art.dart';

/// The world the road runs through - the port of JourneyScenery.vue.
///
/// Pure decoration, excluded from semantics: a screen reader working down this
/// page wants ten levels, not "tree, hill, cloud, tree".
///
/// Same five decisions as the web:
///  1. a real horizon - opaque land with an undulating top, sky above it;
///  2. depth by haze - pale far mountains, dark near ones;
///  3. no green - the land is TEAL, because green means "you were right";
///  4. tokens, never hex - shading by layering white or brand-900 over a token;
///  5. transform and opacity only in every animation.
///
/// Performance: everything that never moves sits in [RepaintBoundary] layers
/// painted once (the land, bands and tufts are one [CustomPainter]); each moving
/// object is its own small boundary that only has its transform changed per
/// frame - the Flutter twin of "compositor-only" CSS animation.
///
/// Every position is computed from the row pitch, never random, so the scenery
/// never jumps when the screen is left and come back to.
class JourneyScenery extends StatelessWidget {
  const JourneyScenery({
    super.key,
    required this.width,
    required this.height,
    required this.row,
    required this.padTop,
    required this.time,
  });

  final double width;
  final double height;
  final double row;
  final double padTop;

  /// Seconds since the map appeared. Frozen at 0 under reduced motion.
  final ValueListenable<double> time;

  double get _horizon => padTop + row * 0.9;
  int get _landRows => math.max(2, ((height - _horizon) / row).ceil());

  static const _kinds = <(String, double, double)>[
    ('pine', 34, 53),
    ('tree', 38, 48),
    ('pine', 26, 40),
    ('bush', 30, 19),
    ('tree', 30, 38),
    ('rock', 26, 17),
    ('pine', 40, 62),
    ('flower', 15, 20),
  ];

  static String _art(String kind) => switch (kind) {
        'pine' => JourneyArt.pine,
        'tree' => JourneyArt.tree,
        'bush' => JourneyArt.bush,
        'rock' => JourneyArt.rock,
        _ => JourneyArt.flower,
      };

  double get _windmillTop => _horizon + row * 1.9;
  double get _cottageTop => _horizon + row * 3.4;
  double get _boatTop => _horizon + row * 1.2;

  List<_Lake> get _lakes => [
        _Lake(top: _horizon + row * 1.0, left: -18, width: 46, height: 74),
        _Lake(top: _horizon + row * 4.5, left: 72, width: 48, height: 80),
      ];

  /// Where a landmark stands, nothing else may.
  List<(bool left, double from, double to)> get _keepOut => [
        (true, _windmillTop - 80, _windmillTop + 80),
        (false, _cottageTop - 60, _cottageTop + 60),
        for (final lake in _lakes) (lake.left < 50, lake.top - 20, lake.top + lake.height),
      ];

  List<_Plant> _foliage() {
    final keepOut = _keepOut;
    final count = math.max(6, _landRows * 2);
    final out = <_Plant>[];

    for (var i = 0; i < count; i++) {
      final onLeft = i % 2 == 0;
      final kind = _kinds[i % _kinds.length];
      final top = _horizon + i * row * 0.5 + (i % 4) * 11;

      final blocked = keepOut.any((z) => z.$1 == onLeft && top > z.$2 && top < z.$3);
      if (blocked) continue;

      out.add(_Plant(
        art: _art(kind.$1),
        w: kind.$2,
        h: kind.$3,
        left: onLeft ? 1 + (i % 3) * 2.5 : 88 - (i % 3) * 2.5,
        top: top,
        opacity: kind.$3 > 40 ? 1 : 0.9,
        sways: i % 3 == 0,
        delay: (i % 5) * 0.9,
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final horizon = _horizon;
    final foliage = _foliage();
    double pct(double p) => width * p / 100;

    Widget plant(_Plant p) => Opacity(
          opacity: p.opacity,
          child: SvgPicture.string(p.art, width: p.w, height: p.h, alignment: Alignment.bottomCenter),
        );

    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // ============================== SKY ==============================

              // The warm band just above the horizon.
              Positioned(
                left: 0,
                right: 0,
                top: horizon - 150,
                height: 150,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.accent300.withValues(alpha: 0),
                        AppColors.accent300.withValues(alpha: 0.42),
                      ],
                    ),
                  ),
                ),
              ),

              // The sun, glowing slowly.
              Positioned(
                top: -40,
                right: -40,
                width: 224,
                height: 224,
                child: _Moving(
                  time: time,
                  builder: (t, child) {
                    final k = pingPong(loopAt(t, 8));
                    return Opacity(
                      opacity: 0.75 + 0.25 * k,
                      child: Transform.scale(scale: 1 + 0.06 * k, child: child),
                    );
                  },
                  child: SvgPicture.string(JourneyArt.sun, width: 224, height: 224),
                ),
              ),

              // Clouds - the slower one is the smaller, so it reads as further.
              for (final c in const [(22.0, 128.0, 78.0, 0.0), (88.0, 96.0, 112.0, -38.0)])
                Positioned(
                  top: c.$1,
                  left: pct(-26),
                  child: _Moving(
                    time: time,
                    builder: (t, child) => Transform.translate(
                      offset: Offset(704 * loopAt(t, c.$3, c.$4), 0),
                      child: child,
                    ),
                    child: SvgPicture.string(JourneyArt.cloud, width: c.$2, height: c.$2 * 52 / 120),
                  ),
                ),

              // Birds.
              for (final b in const [(48.0, 0.0), (124.0, -9.0)])
                Positioned(
                  top: b.$1,
                  left: -40,
                  child: _Moving(
                    time: time,
                    builder: (t, child) {
                      final p = loopAt(t, 26, b.$2);
                      final x = keyframes(p, const [0, 0.5, 1], const [0, 320, 640]);
                      final y = keyframes(p, const [0, 0.5, 1], const [0, -20, 8]);
                      final o = keyframes(p, const [0, 0.08, 0.5, 0.92, 1], const [0, 0.85, 0.85, 0, 0]);
                      return Opacity(opacity: o, child: Transform.translate(offset: Offset(x, y), child: child));
                    },
                    child: SvgPicture.string(JourneyArt.bird, width: 24, height: 12),
                  ),
                ),

              // A balloon, crossing far more slowly than the birds.
              Positioned(
                top: 146,
                left: pct(-20),
                child: _Moving(
                  time: time,
                  builder: (t, child) {
                    final p = loopAt(t, 160);
                    final x = keyframes(p, const [0, 0.5, 1], const [0, 320, 704]);
                    final y = keyframes(p, const [0, 0.5, 1], const [0, -24, 0]);
                    return Transform.translate(offset: Offset(x, y), child: child);
                  },
                  child: SvgPicture.string(JourneyArt.balloon, width: 40, height: 60),
                ),
              ),

              // ============================== LAND =============================
              // Mountains, land, hill bands and lakes: painted once.
              Positioned.fill(
                child: RepaintBoundary(
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: 0,
                        top: horizon - 168,
                        width: width,
                        height: 186,
                        child: SvgPicture.string(JourneyArt.mountains, width: width, height: 186, fit: BoxFit.fill),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _LandPainter(horizon: horizon, row: row, landRows: _landRows),
                        ),
                      ),
                      for (final lake in _lakes)
                        Positioned(
                          top: lake.top,
                          left: pct(lake.left),
                          width: pct(lake.width),
                          height: lake.height,
                          child: SvgPicture.string(
                            JourneyArt.lake,
                            width: pct(lake.width),
                            height: lake.height,
                            fit: BoxFit.fill,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // The boat, rocking.
              Positioned(
                left: pct(9),
                top: _boatTop,
                child: _Moving(
                  time: time,
                  builder: (t, child) {
                    final p = loopAt(t, 4);
                    final k = pingPong(p);
                    final deg = -4 + 8 * k;
                    return Transform.translate(
                      offset: Offset(0, -3 * k),
                      child: Transform.rotate(
                        angle: deg * math.pi / 180,
                        alignment: Alignment.bottomCenter,
                        child: child,
                      ),
                    );
                  },
                  child: SvgPicture.string(JourneyArt.boat, width: 32, height: 32),
                ),
              ),

              // The windmill. Its sails turning are the one bit of motion here a
              // child will actually watch - slow enough to follow one sail round.
              Positioned(
                left: pct(3),
                top: _windmillTop,
                width: 64,
                height: 96,
                child: Stack(
                  children: [
                    RepaintBoundary(child: SvgPicture.string(JourneyArt.windmill, width: 64, height: 96)),
                    _Moving(
                      time: time,
                      builder: (t, child) => Transform.rotate(
                        angle: loopAt(t, 9) * 2 * math.pi,
                        alignment: const Alignment(0, -1 / 3),
                        child: child,
                      ),
                      child: SvgPicture.string(JourneyArt.windmillSails, width: 64, height: 96),
                    ),
                    SvgPicture.string(JourneyArt.windmillHub, width: 64, height: 96),
                  ],
                ),
              ),

              // Cottage, grass and the trees that stand still: painted once.
              Positioned.fill(
                child: RepaintBoundary(
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned(
                        left: pct(84),
                        top: _cottageTop,
                        child: SvgPicture.string(JourneyArt.cottage, width: 56, height: 56 * 46 / 54),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TuftPainter(horizon: horizon, row: row, count: _landRows * 2),
                        ),
                      ),
                      for (final p in foliage.where((p) => !p.sways))
                        Positioned(left: pct(p.left), top: p.top, child: plant(p)),
                    ],
                  ),
                ),
              ),

              // Trees that sway, pivoting at the base like a real trunk.
              for (final p in foliage.where((p) => p.sways))
                Positioned(
                  left: pct(p.left),
                  top: p.top,
                  child: _Moving(
                    time: time,
                    builder: (t, child) {
                      final deg = -2.5 + 5 * pingPong(loopAt(t, 5.5, p.delay));
                      return Transform.rotate(
                        angle: deg * math.pi / 180,
                        alignment: Alignment.bottomCenter,
                        child: child,
                      );
                    },
                    child: plant(p),
                  ),
                ),

              // A butterfly, looping slowly between the verges.
              Positioned(
                top: horizon + row * 2.6,
                left: 0,
                child: _Moving(
                  time: time,
                  builder: (t, child) {
                    final p = loopAt(t, 22);
                    const stops = [0.0, 0.25, 0.5, 0.75, 1.0];
                    final x = keyframes(p, stops, const [32, 128, 224, 128, 32], Curves.easeInOut);
                    final y = keyframes(p, stops, const [0, -24, 8, -16, 0], Curves.easeInOut);
                    final r = keyframes(p, stops, const [0, 8, -6, 6, 0], Curves.easeInOut);
                    return Transform.translate(
                      offset: Offset(x, y),
                      child: Transform.rotate(angle: r * math.pi / 180, child: child),
                    );
                  },
                  child: SvgPicture.string(JourneyArt.butterfly, width: 20, height: 20 * 22 / 28),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lake {
  const _Lake({required this.top, required this.left, required this.width, required this.height});
  final double top;
  final double left;
  final double width;
  final double height;
}

class _Plant {
  const _Plant({
    required this.art,
    required this.w,
    required this.h,
    required this.left,
    required this.top,
    required this.opacity,
    required this.sways,
    required this.delay,
  });
  final String art;
  final double w;
  final double h;
  final double left;
  final double top;
  final double opacity;
  final bool sways;
  final double delay;
}

/// One moving object: rebuilt per tick only as far as its transform, with the
/// drawing itself held in a [RepaintBoundary] so it is never re-rasterised.
class _Moving extends StatelessWidget {
  const _Moving({required this.time, required this.builder, required this.child});
  final ValueListenable<double> time;
  final Widget Function(double t, Widget child) builder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: time,
      child: RepaintBoundary(child: child),
      builder: (_, t, c) => builder(t, c!),
    );
  }
}

/// The teal land under the horizon and the receding bands of hillside on it.
class _LandPainter extends CustomPainter {
  _LandPainter({required this.horizon, required this.row, required this.landRows});
  final double horizon;
  final double row;
  final int landRows;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, size.height),
      Paint()..color = AppColors.teal500,
    );

    final sx = size.width / 320;

    for (var i = 0; i <= landRows; i++) {
      final top = horizon + i * row * 1.15 - 26;
      final flipped = i % 2 == 1;
      // Kept low: these stack, and piled-up highlights wash teal out to mint.
      final opacity = 0.3 + math.min(0.18, i * 0.035);

      Offset p(double x, double y) => Offset(x * sx, top + y);
      final path = Path()..moveTo(p(0, row).dx, p(0, row).dy);

      void cubic(double x1, double y1, double x2, double y2, double x3, double y3) {
        final a = p(x1, y1), b = p(x2, y2), c = p(x3, y3);
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
      }

      if (flipped) {
        path.lineTo(0, top + 44);
        cubic(60, 8, 118, 62, 176, 40);
        cubic(236, 18, 282, 58, 320, 30);
      } else {
        path.lineTo(0, top + 32);
        cubic(48, 62, 112, 14, 168, 36);
        cubic(226, 58, 274, 16, 320, 46);
      }
      path
        ..lineTo(320 * sx, top + row)
        ..close();

      // Sunlit along the crest, falling into shadow underneath.
      final bounds = path.getBounds();
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.3, 1],
          colors: [
            AppColors.white.withValues(alpha: 0.12 * opacity),
            AppColors.white.withValues(alpha: 0.02 * opacity),
            AppColors.brand900.withValues(alpha: 0.2 * opacity),
          ],
        ).createShader(bounds);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) => old.horizon != horizon || old.row != row || old.landRows != landRows;
}

/// Grass along the road's edge - three blades a tuft.
class _TuftPainter extends CustomPainter {
  _TuftPainter({required this.horizon, required this.row, required this.count});
  final double horizon;
  final double row;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    const s = 16 / 22; // w-4 over a 22-unit viewBox
    final paint = Paint()
      ..color = AppColors.brand900.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final left = i % 2 == 0 ? 16 + (i % 3) * 4 : 74 - (i % 3) * 4;
      final ox = size.width * left / 100;
      final oy = horizon + i * row * 0.5 + (i % 3) * 14;

      Offset q(double x, double y) => Offset(ox + x * s, oy + y * s);
      Path blade(double x0, double c1x, double c1y, double c2x, double c2y, double ex, double ey) {
        final a = q(x0, 11), b = q(c1x, c1y), c = q(c2x, c2y), e = q(ex, ey);
        return Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(b.dx, b.dy, c.dx, c.dy, e.dx, e.dy);
      }

      canvas
        ..drawPath(blade(5, 5, 7, 4, 5, 2, 3), paint)
        ..drawPath(blade(11, 11, 6, 11, 4, 11, 2), paint)
        ..drawPath(blade(17, 17, 7, 18, 5, 20, 3), paint);
    }
  }

  @override
  bool shouldRepaint(_TuftPainter old) => old.horizon != horizon || old.row != row || old.count != count;
}
