import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/sound.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';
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
  const JourneyMap({
    super.key,
    required this.levels,
    required this.onSelect,
    this.student,
    this.walkFrom,
    this.onStep,
    this.onArrived,
  });

  final List<JourneyLevel> levels;
  final ValueChanged<JourneyLevel> onSelect;

  /// Whose avatar stands on the road.
  final Student? student;

  /// The level they were last seen on. Behind the current one, they walk it.
  final int? walkFrom;

  /// The walk is setting off for the milestone at this y, from the map's top.
  final ValueChanged<double>? onStep;

  /// Standing on the current level, whether or not there was a walk.
  final ValueChanged<int>? onArrived;

  /// A long absence should not be a long film: only the last few steps play.
  static const int maxSteps = 4;

  /// Where the pin starts: the last stage seen, or simply the current one.
  static int startIndex(List<JourneyLevel> levels, int? walkFrom) {
    final current = currentIndex(levels);
    final from = levels.indexWhere((l) => l.number == walkFrom);
    if (from == -1 || from >= current) return current;
    return math.max(from, current - maxSteps);
  }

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

  /// The y of a milestone's centre, from the top of the map.
  static double yOf(int index) => padTop + index * row;

  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap> with TickerProviderStateMixin {
  /// One clock for every animation on the map, in seconds.
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6);

  /// Where the child is on the road right now, in levels: 2 is standing on the
  /// third milestone, 2.4 is on the way to the fourth. The gold, the discs and
  /// the pin are all drawn from it, so they tell one story during the walk.
  late final _position = ValueNotifier<double>(
    JourneyMap.startIndex(widget.levels, widget.walkFrom).toDouble(),
  );
  late final _step = AnimationController(vsync: this);

  /// The entrance, once per visit: the road draws itself down the map, each
  /// milestone pops up as the road reaches it, then the pin drops on. One
  /// controller for all of it; at 1 (and under reduced motion) nothing here
  /// costs a frame.
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));

  /// How far down the road the intro has drawn, 0..1.
  double get _drawn => Curves.easeInOutCubic.transform((_intro.value / 0.75).clamp(0.0, 1.0));

  /// The whole-number part of [_position], and whether the pin is between two.
  late int _standing = _position.value.floor();
  bool _moving = false;
  bool _walking = false;

  /// The milestone just reached, for its spring and its sparks.
  int? _opened;

  int get _current => JourneyMap.currentIndex(widget.levels);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _walk());
  }

  @override
  void didUpdateWidget(JourneyMap old) {
    super.didUpdateWidget(old);
    if (old.levels == widget.levels || _walking) return;
    if (_current < _standing || _standing >= widget.levels.length) {
      _position.value = _current.toDouble();
      _standing = _current;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _walk());
    }
  }

  /// Hop along the road to the next milestone, let it spring open, and on to
  /// the next until the child is standing where the server says they are.
  Future<void> _walk() async {
    if (!mounted || _walking || widget.levels.isEmpty) return;

    if (_standing < _current) {
      if (Motion.reduced(context)) {
        setState(() => _standing = _current);
        _position.value = _current.toDouble();
      } else {
        _walking = true;
        final quick = _current - _standing > 2;
        // Let the road finish drawing itself before anyone walks it.
        if (_intro.isAnimating) {
          try {
            await _intro.forward().orCancel;
          } on TickerCanceled {
            return;
          }
        }
        await Future<void>.delayed(Motion.enter);

        while (mounted && _standing < _current) {
          final from = _standing;
          widget.onStep?.call(JourneyMap.yOf(from + 1));
          setState(() => _moving = true);

          void move() => _position.value = from + Curves.easeInOut.transform(_step.value);
          _step
            ..duration = Duration(milliseconds: quick ? 1000 : 1600)
            ..addListener(move);
          try {
            await _step.forward(from: 0).orCancel;
          } on TickerCanceled {
            return; // Left the screen mid-walk.
          }
          _step.removeListener(move);
          if (!mounted) return;

          setState(() {
            _position.value = from + 1;
            _standing = from + 1;
            _moving = false;
            _opened = from + 1;
          });
          HapticFeedback.lightImpact();
          if (_standing < _current) await Future<void>.delayed(Motion.enter);
        }
        if (!mounted) return;
        setState(() => _walking = false);
        context.read<Sound>().levelUp();
      }
    }

    widget.onArrived?.call(widget.levels[_current].number);
  }

  /// A level as it looks from where the pin is.
  JourneyLevel _shown(int i) {
    final level = widget.levels[i];
    if (!_moving && _standing >= _current) return level;
    final state = i < _standing || (i == _standing && _moving)
        ? 'done'
        : i == _standing
            ? 'current'
            : 'locked';
    if (state == level.state) return level;
    return level.withState(state);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion freezes all of it, as main.css does on the web.
    final reduce = Motion.reduced(context);
    if (reduce && _ticker.isActive) {
      _ticker.stop();
      _time.value = 0;
    } else if (!reduce && !_ticker.isActive) {
      _ticker.start();
    }
    // The entrance plays once; reduced motion skips straight to the end.
    if (reduce) {
      _intro.value = 1;
    } else if (_intro.value == 0 && !_intro.isAnimating) {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _step.dispose();
    _intro.dispose();
    _position.dispose();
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
      final student = widget.student;
      final opened = _opened;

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
                        painter: _RoadPainter(
                          points: points,
                          position: _position,
                          sx: sx,
                          intro: _intro,
                          drawn: () => _drawn,
                        ),
                      ),
                    ),
                  ),
                ),

                // Light coming off the road already walked - and nothing at all,
                // not even a tick, before there is any.
                if (_standing >= 1)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _MotePainter(
                            motes: _motes(points, _standing, sx),
                            glint: _moving || _walking ? null : _glintAt(points, sx),
                            time: _time,
                            intro: _intro,
                          ),
                        ),
                      ),
                    ),
                  ),

                if (points.isNotEmpty)
                  _fadeIn(0, 0.2, _start((points.first.dx - (student != null && _standing == 0 ? 100 : 0)) * sx)),

                for (final sign in _signs(points)) _fadeIn(0.55, 0.85, _sign(sign, width)),

                for (var i = 0; i < points.length; i++) _node(i, points[i], sx),

                // The burst as a stage opens.
                if (opened != null && opened < points.length)
                  Positioned(
                    left: points[opened].dx * sx,
                    top: points[opened].dy,
                    child: _OpenSparks(key: ValueKey(opened)),
                  ),

                // The child, on the road.
                if (student != null && points.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_position, _time, _intro]),
                        child: RepaintBoundary(child: JourneyPin(student: student)),
                        builder: (_, child) {
                          final pin = _pinAt(points, _position.value, sx);
                          // Drops in once the road is drawn, then bobs gently
                          // while standing still - "you are here".
                          final drop = segment(_intro.value, 0.78, 1, Curves.bounceOut);
                          final idle = _moving || _walking ? 0.0 : pingPong(loopAt(_time.value, 1.6));
                          // 0 on the ground, 1 at the top of a hop or a bob.
                          final air = math.max(pin.hop, idle * 0.5);
                          final lift = -60 * (1 - drop) - 7 * idle - 26 * pin.hop;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Its shadow stays on the ground, shrinking and
                              // fading as the pin leaves it.
                              Positioned(
                                left: pin.at.dx - 12,
                                top: pin.at.dy - 4,
                                child: Transform.scale(
                                  scale: 1 - 0.4 * air,
                                  child: Container(
                                    width: 24,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: AppColors.brand900
                                          .withValues(alpha: (0.35 * drop * (1 - 0.6 * air)).clamp(0.0, 1.0)),
                                      borderRadius: const BorderRadius.all(Radius.elliptical(12, 4)),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: pin.at.dx - JourneyPin.width / 2,
                                top: pin.at.dy - JourneyPin.height + lift,
                                child: Opacity(
                                  opacity: drop.clamp(0.0, 1.0),
                                  // Leans into the walk and squashes as it
                                  // lands, pivoting on its tip.
                                  child: Transform(
                                    alignment: Alignment.bottomCenter,
                                    transform: Matrix4.rotationZ(pin.lean)
                                      ..scaleByDouble(1 + pin.squash * 0.5, 1 - pin.squash, 1, 1),
                                    child: child,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                if (points.isNotEmpty) _fadeIn(0.6, 0.95, _castle(points.last.dx * sx, height)),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// Hops a stage. Three, landing on the ground at both ends.
  static const _hops = 3;

  /// Where the pin's tip rests - on the disc's upper half, or along the road -
  /// and how it is carrying itself there.
  ///
  /// `hop` is 0 on the ground and 1 at the top of a hop; `squash` is how far it
  /// flattens as it touches down; `lean` is the tilt into the direction of
  /// travel, in radians.
  ({Offset at, double hop, double squash, double lean}) _pinAt(List<Offset> points, double position, double sx) {
    final i = position.floor().clamp(0, points.length - 1);
    final t = position - i;
    if (t <= 0 || i + 1 >= points.length) {
      return (at: Offset(points[i].dx * sx, points[i].dy - 22), hop: 0, squash: 0, lean: 0);
    }

    final at = _roadHead(points[i], points[i + 1], t).last;
    final hop = math.sin(t * math.pi * _hops).abs();
    // The last sliver before each touch-down, and the first after it.
    final squash = 0.14 * math.pow(1 - hop, 6);
    // Into the bend: the road runs left or right of straight down.
    final heading = (points[i + 1].dx - points[i].dx).sign;
    final lean = heading * 0.16 * math.sin(t * math.pi);
    return (at: Offset(at.dx * sx, at.dy - 22), hop: hop, squash: squash.toDouble(), lean: lean);
  }

  /// The glint's path down the gold road: the milestones walked, in pixels.
  List<Offset>? _glintAt(List<Offset> points, double sx) {
    if (_standing < 1 || points.length < 2) return null;
    return [for (var i = 0; i <= _standing && i < points.length; i++) Offset(points[i].dx * sx, points[i].dy)];
  }

  Widget _node(int i, Offset point, double sx) {
    final level = _shown(i);
    // The tag hangs on the INSIDE - towards the middle, where there is room.
    final tagOnLeft = point.dx > JourneyMap.centre;
    final x = point.dx * sx;

    // Each milestone pops up as the drawing road reaches it.
    final n = widget.levels.length;
    final start = n <= 1 ? 0.0 : 0.69 * i / (n - 1);

    return Positioned(
      left: x - JourneyNode.discOffset(tagOnLeft),
      top: point.dy - JourneyNode.disc / 2,
      child: _PopIn(
        intro: _intro,
        start: start,
        end: start + 0.22,
        alignment: tagOnLeft ? Alignment.centerRight : Alignment.centerLeft,
        child: JourneyNode(
          level: level,
          tagOnLeft: tagOnLeft,
          time: _time,
          justOpened: i == _opened,
          onOpen: () => widget.onSelect(widget.levels[i]),
        ),
      ),
    );
  }

  /// Fades [child] (a Positioned) in over the [from]..[to] slice of the intro.
  Widget _fadeIn(double from, double to, Widget child) {
    if (child is! Positioned) return child;
    return Positioned(
      left: child.left,
      top: child.top,
      right: child.right,
      bottom: child.bottom,
      width: child.width,
      height: child.height,
      child: AnimatedBuilder(
        animation: _intro,
        child: child.child,
        builder: (_, inner) {
          final k = segment(_intro.value, from, to, Curves.easeOutCubic);
          return Opacity(opacity: k, child: Transform.translate(offset: Offset(0, 10 * (1 - k)), child: inner));
        },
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
                      angle: deg(-12 + 24 * pingPong(loopAt(t, 2.4))),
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
      // Where the pin stands just below a sign, the pin needs the space.
      if (sign.$2 + 1 == _standing + (_moving ? 1 : 0)) continue;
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
        style: AppText.display(size: AppText.xs, color: AppColors.brand700, height: 1.3),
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

  /// The castle under the last milestone drawn. The road itself never ends.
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
                      'MORE LEVELS AHEAD',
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

/// The first [t] of the road between two milestones, as a cubic of its own
/// (de Casteljau): its two control points and where it ends.
List<Offset> _roadHead(Offset a, Offset d, double t) {
  final b = Offset(a.dx, a.dy + JourneyMap.row / 2);
  final c = Offset(d.dx, d.dy - JourneyMap.row / 2);
  final ab = Offset.lerp(a, b, t)!;
  final bc = Offset.lerp(b, c, t)!;
  final cd = Offset.lerp(c, d, t)!;
  final abc = Offset.lerp(ab, bc, t)!;
  return [ab, abc, Offset.lerp(abc, Offset.lerp(bc, cd, t), t)!];
}

/// The child on the road: their own avatar in a map pin, tip at the bottom.
class JourneyPin extends StatelessWidget {
  const JourneyPin({super.key, required this.student});
  final Student student;

  static const double width = 44;
  static const double height = 50;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              bottom: 2,
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(width: 12, height: 12, color: AppColors.accent400),
              ),
            ),
            Container(
              width: width,
              height: width,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white,
                border: Border.all(color: AppColors.accent400, width: 2),
                boxShadow: AppShadows.lift,
              ),
              child: UiAvatar(
                name: student.name,
                src: student.avatar,
                gender: student.gender,
                size: UiAvatarSize.sm,
                ring: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A level opening: a gold ring rolls out from the disc and two rings of
/// sparks fly after it, once.
class _OpenSparks extends StatelessWidget {
  const _OpenSparks({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      // Finished, and so painting nothing, at once under reduced motion.
      child: Entrance(
        duration: Motion.slow,
        curve: Curves.linear,
        builder: (t, _) => CustomPaint(painter: _SparkPainter(t)),
        child: const SizedBox.shrink(),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.t);
  final double t;

  static const _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;

    // The ring: out fast, thinning as it goes.
    final ring = segment(t, 0, 0.6, Motion.out);
    if (ring < 1) {
      canvas.drawCircle(
        Offset.zero,
        lerp(JourneyNode.disc / 2, 78, ring),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lerp(7, 1, ring)
          ..color = AppColors.accent300.withValues(alpha: 0.9 * (1 - ring)),
      );
    }

    // The sparks: every other one smaller, later and whiter, so the burst has
    // depth rather than being one ring of dots.
    final paint = Paint();
    for (var i = 0; i < _count; i++) {
      final near = i.isOdd;
      final k = segment(t, near ? 0.12 : 0, near ? 0.9 : 1, Motion.out);
      if (k <= 0 || k >= 1) continue;
      paint.color = (near ? AppColors.white : AppColors.accent300).withValues(alpha: 1 - k);
      canvas.drawCircle(
        Offset.fromDirection(i / _count * 2 * math.pi, (near ? 52 : 84) * k),
        (near ? 3.5 : 5.5) * (1 - k),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.t != t;
}

class _Mote {
  const _Mote({required this.x, required this.y, required this.delay});
  final double x;
  final double y;
  final double delay;
}

class _MotePainter extends CustomPainter {
  _MotePainter({required this.motes, required this.glint, required this.time, required this.intro})
      : super(repaint: time);
  final List<_Mote> motes;

  /// The milestones the glint runs through, or null when there is none.
  final List<Offset>? glint;
  final ValueListenable<double> time;
  final Animation<double> intro;

  /// Seconds the glint spends on one stretch, and resting between runs.
  static const _glintStretch = 0.5;
  static const _glintRest = 4.5;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    if (t == 0) return; // frozen under reduced motion: nothing drifting
    if (intro.value < 0.8) return; // not until the road is drawn

    final paint = Paint();
    for (final m in motes) {
      final p = loopAt(t, 4.5, m.delay);
      final e = Curves.easeOut.transform(p);
      final o = keyframes(p, const [0, 0.4, 1], const [0, 0.9, 0], Curves.easeOut);
      if (o <= 0) continue;
      paint.color = AppColors.white.withValues(alpha: o);
      canvas.drawCircle(Offset(m.x, m.y + 3 - 18 * e), 3 * (0.4 + 0.6 * e), paint);
    }

    // A glint of light running down the gold road, then a rest.
    final path = glint;
    if (path == null) return;
    final stretches = path.length - 1;
    final run = stretches * _glintStretch;
    final at = t % (run + _glintRest);
    if (at >= run) return;
    final along = at / _glintStretch;
    final i = along.floor().clamp(0, stretches - 1);
    final spot = _roadHead(path[i], path[i + 1], along - i).last;
    // Fades in over the first stretch and out over the last.
    final o = math.min(1.0, math.min(along, stretches - along) * 2);
    canvas
      ..drawCircle(spot, 9, paint..color = AppColors.white.withValues(alpha: 0.35 * o))
      ..drawCircle(spot, 4.5, paint..color = AppColors.white.withValues(alpha: 0.9 * o));
  }

  @override
  bool shouldRepaint(_MotePainter old) => old.motes != motes || old.glint != glint;
}

/// Five strokes make a road rather than a line, widest first: the shadow it
/// casts, a kerb, the surface, the walked stretch in gold, and centre dots.
class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.points,
    required this.position,
    required this.sx,
    required this.intro,
    required this.drawn,
  }) : super(repaint: Listenable.merge([position, intro]));
  final List<Offset> points;
  final ValueListenable<double> position;
  final double sx;

  /// The entrance; while it runs, only the first [drawn] of the road is painted.
  final Animation<double> intro;
  final double Function() drawn;

  static double _length(Path path) => path.computeMetrics().fold<double>(0, (t, m) => t + m.length);

  /// The first [fraction] of [path] by length - the road drawing itself in.
  static Path _upTo(Path path, double fraction) {
    if (fraction >= 1) return path;
    final out = Path();
    var left = _length(path) * fraction;
    for (final m in path.computeMetrics()) {
      if (left <= 0) break;
      out.addPath(m.extractPath(0, math.min(left, m.length)), Offset.zero);
      left -= m.length;
    }
    return out;
  }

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

  /// Up to the pin, part of a stretch included.
  Path? _walked() {
    final i = position.value.floor().clamp(0, points.length - 1);
    final t = position.value - i;
    final path = _road(0, i);
    if (t <= 0 || i + 1 >= points.length) return path;

    final [b, c, d] = _roadHead(points[i], points[i + 1], t);
    return (path ?? (Path()..moveTo(points[i].dx * sx, points[i].dy)))
      ..cubicTo(b.dx * sx, b.dy, c.dx * sx, c.dy, d.dx * sx, d.dy);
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

  /// The whole road, measured once per painter rather than once per frame.
  /// It is one unbroken line, so one metric covers it.
  late final Path? _full = _road(0, points.length - 1);
  late final PathMetric? _fullMetric = _full?.computeMetrics().firstOrNull;

  @override
  void paint(Canvas canvas, Size size) {
    final full = _full;
    final metric = _fullMetric;
    if (full == null || metric == null) return;
    final fraction = drawn();
    if (fraction <= 0) return;
    final reached = metric.length * fraction;
    final whole = fraction >= 1 ? full : metric.extractPath(0, reached);

    // The gold follows the drawing pen: never past where the road has reached.
    var walked = _walked();
    if (walked != null && fraction < 1) {
      final walkedLength = _length(walked);
      if (walkedLength > 0) walked = _upTo(walked, (reached / walkedLength).clamp(0.0, 1.0));
    }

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

    // While the road is still drawing, a bright tip leads the eye down it.
    if (fraction < 1) {
      final at = metric.getTangentForOffset(reached)?.position;
      if (at != null) {
        canvas
          ..drawCircle(at, 17, Paint()..color = AppColors.accent300.withValues(alpha: 0.45))
          ..drawCircle(at, 9, Paint()..color = AppColors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.points != points || old.sx != sx;
}

/// Scales and fades [child] up over its slice of the shared intro. Once the
/// intro is done the controller is still, so nothing here rebuilds again.
class _PopIn extends StatelessWidget {
  const _PopIn({
    required this.intro,
    required this.start,
    required this.end,
    required this.alignment,
    required this.child,
  });

  final Animation<double> intro;
  final double start;
  final double end;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      child: child,
      builder: (_, child) {
        // The same two wrappers at rest as in motion, so the node underneath
        // keeps its state when the intro finishes.
        final k = segment(intro.value, start, end, Curves.easeOutBack);
        return Opacity(
          opacity: k.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.3 + 0.7 * k, alignment: alignment, child: child),
        );
      },
    );
  }
}
