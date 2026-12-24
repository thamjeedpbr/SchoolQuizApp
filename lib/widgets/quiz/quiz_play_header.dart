// Ports of QuizPlayHeader.vue, QuizSetTimer.vue and QuizAutoSubmitBar.vue.

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../app/app_shell.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'quiz_motion.dart';

/// The bar above a question: a way out, what is being practised, the points
/// earned so far, and how far through the set you are.
class QuizPlayHeader extends StatelessWidget {
  const QuizPlayHeader({
    super.key,
    required this.title,
    required this.done,
    required this.total,
    required this.points,
    required this.soundOn,
    required this.onToggleSound,
    required this.onBack,
  });

  final String title;

  /// Answers given in the current set, and how many it holds.
  final int done;
  final int total;

  /// Points earned this session. Rolls up rather than jumping.
  final int points;
  final bool soundOn;
  final VoidCallback onToggleSound;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    // Hidden on a phone, as on the web: the points and the count matter more
    // than the title, and all three do not fit at 375px.
    final wide = MediaQuery.sizeOf(context).width >= 640;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Semantics(
            label: 'Back to dashboard',
            button: true,
            excludeSemantics: true,
            onTap: onBack,
            child: UiButton(
              label: 'Back',
              variant: UiButtonVariant.ghost,
              size: UiButtonSize.sm,
              icon: const QuizPathIcon('M16 10H5m0 0 4-4m-4 4 4 4', size: 16, strokeWidth: 2.2),
              onPressed: onBack,
            ),
          ),
          SizedBox(width: wide ? 12 : 8),
          if (wide)
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(size: AppText.lg, color: AppColors.ink900),
                ),
              ),
            )
          else
            const Spacer(),
          if (total > 0) ...[
            Semantics(
              label: '$done of $total questions answered in this set',
              excludeSemantics: true,
              child: UiChip('$done / $total', tone: UiTone.brand, small: false),
            ),
            const SizedBox(width: 8),
          ],
          Semantics(
            button: true,
            toggled: soundOn,
            label: soundOn ? 'Turn sound off' : 'Turn sound on',
            excludeSemantics: true,
            onTap: onToggleSound,
            child: InkResponse(
              onTap: onToggleSound,
              radius: 22,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: PathIcon(
                    soundOn
                        ? 'M11 5 6 9H3v6h3l5 4V5Z M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13'
                        : 'M11 5 6 9H3v6h3l5 4V5Z M16 9l5 6m0-6-5 6',
                    size: 20,
                    color: AppColors.ink500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          PointsPill(points: points),
        ],
      ),
    );
  }
}

/// The star-on-amber points pill. The count rolls up over 0.7s, ease-out, and
/// the pill bumps, so the number visibly earns the stars arriving at it.
class PointsPill extends StatefulWidget {
  const PointsPill({super.key, required this.points});
  final int points;

  @override
  State<PointsPill> createState() => _PointsPillState();
}

class _PointsPillState extends State<PointsPill> with SingleTickerProviderStateMixin {
  late final AnimationController _count = AnimationController(vsync: this, duration: Motion.slow);
  late int _from = widget.points;
  late int _to = widget.points;

  @override
  void didUpdateWidget(PointsPill old) {
    super.didUpdateWidget(old);
    if (widget.points == old.points) return;

    _from = _shown;
    _to = widget.points;

    if (Motion.reduced(context)) {
      _from = _to;
      _count.value = 1;
      return;
    }

    _count.forward(from: 0);
  }

  int get _shown {
    final t = 1 - (1 - _count.value) * (1 - _count.value) * (1 - _count.value);
    return (_from + (_to - _from) * t).round();
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${widget.points} points this session',
      excludeSemantics: true,
      child: Pulse(
        trigger: widget.points,
        peak: 1.12,
        duration: Motion.enter,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: AppColors.accent400, borderRadius: AppRadii.pillBorder),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Emoji('⭐', size: 16),
              const SizedBox(width: 6),
              AnimatedBuilder(
                animation: _count,
                builder: (_, _) => Text(
                  fmtNum(_shown),
                  style: AppText.display(size: AppText.sm, color: AppColors.ink900, height: 1.2)
                      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The clock on a timed set: a draining bar and the seconds left. Orange for
/// the last ten seconds, never red - red means "your answer was wrong".
class QuizSetTimer extends StatelessWidget {
  const QuizSetTimer({super.key, required this.remaining, required this.fraction, required this.urgent});

  /// Whole seconds left.
  final int remaining;

  /// 1 at the start of the set, 0 at the buzzer.
  final double fraction;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final clock = '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}';
    final tone = urgent ? AppColors.accent600 : AppColors.brand600;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Time for this set of 5',
                  style: AppText.body(size: AppText.base, weight: FontWeight.w700, color: AppColors.ink500),
                ),
              ),
              Semantics(
                label: '$clock left in this set',
                excludeSemantics: true,
                child: AnimatedDefaultTextStyle(
                  duration: Motion.of(context, Motion.fast),
                  curve: Motion.standard,
                  // Big enough to read at a glance, mid-question.
                  style: AppText.display(size: 28, color: urgent ? AppColors.ink900 : AppColors.ink700, height: 1)
                      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  child: Text(clock),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.ink200.withValues(alpha: 0.7),
              borderRadius: AppRadii.pillBorder,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.centerLeft,
            // Linear, not eased: a clock that slows as it empties is lying.
            child: AnimatedFractionallySizedBox(
              duration: Motion.of(context, Motion.base),
              curve: Curves.linear,
              widthFactor: fraction.clamp(0.0, 1.0),
              heightFactor: 1,
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.base),
                decoration: BoxDecoration(color: tone, borderRadius: AppRadii.pillBorder),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pause between choosing an answer and it being sent: a bar that runs
/// out, and "Wait" to stop it. Only shown when AppConfig.autoSubmitMs > 0.
class QuizAutoSubmitBar extends StatelessWidget {
  const QuizAutoSubmitBar({super.key, required this.progress, required this.onCancel});
  final double progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.brand600,
        borderRadius: AppRadii.pillBorder,
        boxShadow: AppShadows.lift,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'Sending your answer…',
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.white),
                  ),
                ),
              ),
              // A small pill in a 44px target.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCancel,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: kMinTap, minHeight: kMinTap),
                  child: Center(
                    widthFactor: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: ShapeDecoration(
                        color: AppColors.white.withValues(alpha: 0.2),
                        shape: const StadiumBorder(),
                      ),
                      child: Text('Wait', style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.white)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.25),
              borderRadius: AppRadii.pillBorder,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.centerLeft,
            // Eases across the gaps between the 40ms ticks; none under reduced motion.
            child: AnimatedFractionallySizedBox(
              duration: Motion.of(context, const Duration(milliseconds: 75)),
              curve: Curves.linear,
              widthFactor: progress.clamp(0.0, 1.0),
              heightFactor: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill))),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
