import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// What one milestone means, opened by tapping it - the port of
/// JourneyLevelSheet.vue.
///
/// A level is an XP threshold, not a lesson to enter, so this sheet explains
/// rather than launches, and a locked level ends at the Play button. A level
/// already passed can be played again: that serves the questions pinned to it,
/// and lasts only while the child stays on that replay.
///
/// [onReturn] runs when the child comes back from playing, so the map can recount.
Future<void> showJourneyLevelSheet(
  BuildContext context,
  JourneyLevel level,
  LevelStanding standing, {
  VoidCallback? onReturn,
}) {
  // Navigation goes through the screen's context, after the sheet has closed.
  Future<void> go(BuildContext sheet, String to) async {
    Navigator.of(sheet).pop();
    await context.push(to);
    onReturn?.call();
  }

  return showUiSheet<void>(
    context,
    title: 'Level ${level.number}',
    builder: (sheet) => JourneyLevelSheetBody(
      level: level,
      standing: standing,
      onGo: (to) => go(sheet, to),
    ),
  );
}

class JourneyLevelSheetBody extends StatelessWidget {
  const JourneyLevelSheetBody({super.key, required this.level, required this.standing, required this.onGo});

  final JourneyLevel level;
  final LevelStanding standing;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context) {
    final body = AppText.body(size: 14, color: AppColors.ink600);

    final explain = switch (level.state) {
      'done' => Text(
          'You have cleared this level. It stays yours for good.'
          '${level.newQuestions > 0 ? '' : ' Practise it again any time for more XP.'}',
          style: body,
        ),
      'current' => Text(
          'Every answer earns XP, and XP takes you up. Keep answering to climb to the next level.',
          style: body,
        ),
      _ => Text.rich(
          TextSpan(
            style: body,
            children: [
              TextSpan(text: 'Opens at ${fmtNum(level.xpRequired)} XP - that is '),
              TextSpan(
                text: '${fmtNum(level.xpToUnlock)} XP',
                style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink900),
              ),
              const TextSpan(text: ' still to earn.'),
            ],
          ),
        ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LevelHero(level: level),
        const SizedBox(height: 16),

        // The one number that explains everything on this screen.
        explain,

        if (level.state == 'current') ...[
          const SizedBox(height: 16),
          Semantics(
            label: 'Progress through level ${level.number}',
            value: '${standing.percent.round()}%',
            child: _GrowingBar(fraction: standing.percent / 100),
          ),
          const SizedBox(height: 6),
          Text(
            '${fmtNum(standing.xpIntoLevel)} XP into this level · ${fmtNum(standing.xpToNext)} to go',
            style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.ink500),
          ),
        ],

        const SizedBox(height: 16),
        // New questions on a level already reached: the replay serves them first.
        if (level.newQuestions > 0) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.accent300.withValues(alpha: 0.4),
              borderRadius: AppRadii.cardBorder,
            ),
            child: Row(
              children: [
                const UiIcon('new-questions', size: 40, fallback: Emoji('🆕', size: 20)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${level.newQuestions} new ${level.newQuestions == 1 ? 'question' : 'questions'} here. '
                    'Get them right first time for extra XP!',
                    style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink900),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (level.state == 'done' || level.newQuestions > 0) ...[
          UiButton(
            label: level.newQuestions > 0 ? 'Play the new questions' : 'Practise Level ${level.number} again',
            block: true,
            onPressed: () => onGo('/app/play?level=${level.number}'),
          ),
          const SizedBox(height: 16),
          UiButton(
            label: 'Carry on from my level',
            variant: UiButtonVariant.secondary,
            block: true,
            onPressed: () => onGo('/app/play'),
          ),
        ] else
          UiButton(label: 'Answer questions', block: true, onPressed: () => onGo('/app/play')),
      ],
    );
  }
}

/// The top of the sheet: the level's own disc on a flat brand panel, popping in,
/// with what this level means to the child in one glance - three gold stars
/// for cleared, a pin for "you are here", a padlock for not yet.
class _LevelHero extends StatelessWidget {
  const _LevelHero({required this.level});
  final JourneyLevel level;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final (Color numberColour, Color ring) = switch (level.state) {
      'done' => (AppColors.brand700, AppColors.accent400),
      'current' => (AppColors.pink500, AppColors.pink300),
      _ => (AppColors.ink400, AppColors.ink300),
    };

    Widget disc = Container(
      width: 68,
      height: 68,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.white,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 4),
        boxShadow: AppShadows.lift,
      ),
      child: Text('${level.number}', style: AppText.display(size: 28, color: numberColour, height: 1)),
    );
    disc = _Entrance(
      delay: 0,
      reduce: reduce,
      builder: (k, child) => Transform.scale(
        scale: 0.5 + 0.5 * k,
        child: Transform.rotate(angle: (1 - k) * -0.4, child: child),
      ),
      child: disc,
    );

    final Widget badge = switch (level.state) {
      'done' => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              _Entrance(
                delay: 180 + i * 120,
                reduce: reduce,
                builder: (k, child) => Opacity(
                  opacity: k.clamp(0.0, 1.0),
                  child: Transform.scale(scale: 0.4 + 0.6 * k, child: child),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: Transform.translate(
                    // The middle star sits a little higher, like a crown.
                    offset: Offset(0, i == 1 ? -3 : 0),
                    child: Emoji('⭐', size: i == 1 ? 22 : 18),
                  ),
                ),
              ),
          ],
        ),
      'current' => _pill('📍 You are here', AppColors.white, AppColors.pink600),
      _ => _pill('🔒 Locked', AppColors.white.withValues(alpha: 0.2), AppColors.white),
    };

    return Semantics(
      label: 'Level ${level.number}${level.title != null ? ', ${level.title}' : ''}, '
          '${switch (level.state) { 'done' => 'cleared', 'current' => 'you are here', _ => 'locked' }}',
      container: true,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.brand600,
            borderRadius: AppRadii.cardBorder,
            boxShadow: AppShadows.lift,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Two soft blooms, as on every hero.
              Positioned(top: -50, right: -40, child: _bloom(130)),
              Positioned(bottom: -60, left: 60, child: _bloom(100)),
              Row(
                children: [
                  disc,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          level.title ?? 'Level ${level.number}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.display(size: 20, color: AppColors.white),
                        ),
                        const SizedBox(height: 6),
                        badge,
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _pill(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: AppRadii.pillBorder),
        child: Text(text, style: AppText.body(size: 12, weight: FontWeight.w800, color: fg)),
      );

  static Widget _bloom(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.white.withValues(alpha: 0.08)),
      );
}

/// Plays [builder] once, 0 -> 1 on the pop curve, after [delay] ms. Under
/// reduced motion it is simply at 1.
class _Entrance extends StatefulWidget {
  const _Entrance({required this.delay, required this.reduce, required this.builder, required this.child});

  final int delay;
  final bool reduce;
  final Widget Function(double k, Widget child) builder;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void initState() {
    super.initState();
    if (widget.reduce) {
      _c.value = 1;
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delay), () {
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
      builder: (_, child) => widget.builder(Motion.bounce.transform(_c.value), child!),
    );
  }
}

/// The current level's progress, filling from empty as the sheet opens.
class _GrowingBar extends StatelessWidget {
  const _GrowingBar({required this.fraction});
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final target = fraction.clamp(0.0, 1.0);
    return Container(
      height: 12,
      decoration: BoxDecoration(color: AppColors.ink200.withValues(alpha: 0.7), borderRadius: AppRadii.pillBorder),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? target : 0, end: target),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => FractionallySizedBox(
          widthFactor: math.max(v, 0.0),
          heightFactor: 1,
          child: DecoratedBox(decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.pillBorder)),
        ),
      ),
    );
  }
}
