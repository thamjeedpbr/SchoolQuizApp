// Port of QuizBadgeUnlock.vue - "New badge unlocked!", the full-screen moment a
// badge is won.
//
// A padlock rattles, bursts open, and the badge arrives: a vehicle drives in, a
// rocket or helicopter flies up, anything else bounces out of the lock. Several
// badges in one set play one after another. With reduced motion it simply shows
// its last frame.

import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/sound.dart';
import '../../theme/tokens.dart';
import '../reward/reward_badge_icon.dart';
import '../ui/ui.dart';
import 'quiz_level_up.dart';
import 'quiz_motion.dart';

enum _Entrance { drive, fly, pop }

class QuizBadgeUnlock extends StatefulWidget {
  const QuizBadgeUnlock({super.key, required this.badges, required this.onClose});
  final List<EarnedBadge> badges;
  final VoidCallback onClose;

  @override
  State<QuizBadgeUnlock> createState() => _QuizBadgeUnlockState();
}

class _QuizBadgeUnlockState extends State<QuizBadgeUnlock> with TickerProviderStateMixin {
  /// Long enough for the confetti's two falls; the badge has landed by 2.4s.
  static const _totalMs = 9500;

  late final AnimationController _stage =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _totalMs));
  late final AnimationController _rays = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  int _index = 0;
  bool _still = false;

  EarnedBadge get _badge => widget.badges[_index];
  bool get _isLast => _index >= widget.badges.length - 1;

  static const _vehicles = '🏎🚓🚒🛻🚗🚙🚕🚌🚚🚛🚜🏍🚲🚂';
  static const _flyers = '🚀🚁✈🛸🎈';

  /// By the picture rather than the badge's code, so a car an administrator
  /// adds tomorrow drives in as well.
  _Entrance get _entrance {
    final first = (_badge.icon ?? '').runes.firstOrNull;
    if (first == null) return _Entrance.pop;
    if (_vehicles.runes.contains(first)) return _Entrance.drive;
    if (_flyers.runes.contains(first)) return _Entrance.fly;
    return _Entrance.pop;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fanfare();
      _fetchPictures();
    });
  }

  /// Uploaded pictures load while the padlock rattles, to be there when it bursts.
  void _fetchPictures() {
    if (!mounted) return;
    for (final badge in widget.badges) {
      final url = badge.iconUrl ?? '';
      // A picture that will not load shows the emoji: see RewardBadgeIcon.
      if (url.isNotEmpty) precacheImage(CachedNetworkImageProvider(url), context, onError: (_, _) {});
    }
  }

  void _fanfare() {
    if (mounted) context.read<Sound>().levelUp();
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

  void _next() {
    if (_isLast) {
      widget.onClose();
      return;
    }
    setState(() => _index += 1);
    if (!_still) _stage.forward(from: 0);
    _fanfare();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'New badge unlocked: ${_badge.name}.',
      child: Container(
        decoration: const BoxDecoration(gradient: AppGradients.primary),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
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
              builder: (context, _) => _buildStage(_stage.value * _totalMs, size),
            ),
          ],
        ),
      ),
    );
  }

  /// 0 - 1.1s: the padlock lands, rattles harder, then bursts.
  Widget _lock(double ms) {
    final t = (ms / 1100).clamp(0.0, 1.0);
    if (t >= 1) return const SizedBox();

    final double scale, opacity, angle;
    if (t < 0.18) {
      scale = lerp(0.3, 1, t / 0.18);
      opacity = t / 0.18;
      angle = 0;
    } else if (t < 0.85) {
      scale = lerp(1, 1.1, (t - 0.18) / 0.67);
      opacity = 1;
      angle = 12 * math.sin((t - 0.18) / 0.67 * math.pi * 6);
    } else {
      final k = (t - 0.85) / 0.15;
      scale = lerp(1.1, 1.9, k);
      opacity = 1 - k;
      angle = 0;
    }

    return Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: deg(angle),
        child: Transform.scale(scale: scale, child: const Emoji('🔒', size: 88)),
      ),
    );
  }

  Widget _arriving(double ms, Size screen) {
    final raw = segment(ms, 1100, 2100);
    if (raw == 0) return const SizedBox();

    final icon = RewardBadgeIcon(url: _badge.iconUrl, size: 96, emoji: Emoji(_badge.icon ?? '🏅', size: 96));

    switch (_entrance) {
      // Vehicle emoji face left, so they come in from the right and brake.
      case _Entrance.drive:
        final k = const Cubic(0.16, 1, 0.3, 1).transform(raw);
        final x = k < 0.7 ? lerp(screen.width, -14, k / 0.7) : lerp(-14, 0, (k - 0.7) / 0.3);
        return Transform.translate(offset: Offset(x, 0), child: icon);
      case _Entrance.fly:
        final k = const Cubic(0.22, 1.2, 0.36, 1).transform(raw);
        return Transform.translate(
          offset: Offset(lerp(-0.4 * screen.width, 0, k), lerp(0.8 * screen.height, 0, k)),
          child: Transform.scale(scale: lerp(0.5, 1, k), child: icon),
        );
      case _Entrance.pop:
        final k = bounceOut.transform(raw);
        return Transform.rotate(angle: deg(lerp(-160, 0, k)), child: Transform.scale(scale: k, child: icon));
    }
  }

  Widget _buildStage(double ms, Size screen) {
    final medal = bounceOut.transform(segment(ms, 1000, 1500));
    final spark = segment(ms, 1500, 2400, Curves.easeOut);
    final words = segment(ms, 1600, 2100, Curves.easeOut);
    final cta = segment(ms, 2000, 2400, Curves.easeOut);
    final badge = _badge;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_still) CelebrationConfetti(ms: ms, screen: screen),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              // The badge drives in from outside this column.
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: 192,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Transform.scale(
                              scale: medal,
                              child: Container(
                                width: 192,
                                height: 192,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.white,
                                  border: Border.all(color: AppColors.accent400, width: 7),
                                  boxShadow: AppShadows.lift,
                                ),
                              ),
                            ),
                            if (!_still) _lock(ms),
                            _arriving(ms, screen),
                            if (spark > 0 && spark < 1)
                              for (var i = 0; i < 14; i++)
                                Transform.translate(
                                  offset: Offset.fromDirection(i / 14 * math.pi * 2, 150 * spark),
                                  child: Opacity(
                                    opacity: 1 - spark,
                                    child: Container(
                                      width: 12,
                                      height: 12,
                                      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.accent300),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: words,
                      child: Transform.translate(
                        offset: Offset(0, lerp(16, 0, words)),
                        child: Column(
                          children: [
                            Text(
                              'NEW BADGE UNLOCKED!',
                              textAlign: TextAlign.center,
                              style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.accent300),
                            ),
                            const SizedBox(height: 4),
                            Semantics(
                              header: true,
                              child: Text(
                                badge.name,
                                textAlign: TextAlign.center,
                                style: AppText.display(size: AppText.xl4, color: AppColors.white),
                              ),
                            ),
                            if ((badge.description ?? '').isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                badge.description!,
                                textAlign: TextAlign.center,
                                style: AppText.body(
                                  size: 16,
                                  weight: FontWeight.w600,
                                  color: AppColors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    IgnorePointer(
                      ignoring: cta < 0.5,
                      child: Opacity(
                        opacity: cta,
                        child: Column(
                          children: [
                            UiButton(
                              label: _isLast ? 'Yay! Keep going' : 'See the next one',
                              variant: UiButtonVariant.white,
                              size: UiButtonSize.lg,
                              block: true,
                              onPressed: _next,
                            ),
                            if (widget.badges.length > 1) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${_index + 1} of ${widget.badges.length}',
                                style: AppText.body(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: AppColors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ],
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
}
