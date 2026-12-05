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
Future<void> showJourneyLevelSheet(BuildContext context, JourneyLevel level, LevelStanding standing) {
  // Navigation goes through the screen's context, after the sheet has closed.
  void go(BuildContext sheet, String to) {
    Navigator.of(sheet).pop();
    context.push(to);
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

  /// How far through the CURRENT level they are. The denominator is the SPAN of
  /// this level, not `xp_for_next` (the next level's absolute threshold).
  double get _percent {
    final toNext = standing.xpToNext;
    if (toNext == null) return 100;
    final span = standing.xpIntoLevel + toNext;
    return span > 0 ? ((standing.xpIntoLevel / span) * 100).clamp(0, 100).toDouble() : 100;
  }

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (level.state) {
      'done' => (AppColors.brand600, AppColors.white),
      'current' => (AppColors.pink500, AppColors.white),
      _ => (AppColors.ink300, AppColors.ink600),
    };

    final xp = fmtNum(level.xpRequired);
    final body = AppText.body(size: 14, color: AppColors.ink600);

    final explain = switch (level.state) {
      'done' => Text(
          'You passed this at $xp XP. Nothing here can be lost - levels are worked out from your total XP, so this one stays yours.',
          style: body,
        ),
      'current' => Text('You reached this at $xp XP. Keep answering to climb to the next one.', style: body),
      _ => Text.rich(
          TextSpan(
            style: body,
            children: [
              TextSpan(text: 'Opens at $xp XP - that is '),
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
        Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Text('${level.number}', style: AppText.display(size: 24, color: fg, height: 1)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    level.title ?? 'Level ${level.number}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(size: 18, color: AppColors.ink900),
                  ),
                  const SizedBox(height: 2),
                  UiChip(
                    switch (level.state) { 'done' => 'Cleared', 'current' => 'You are here', _ => 'Locked' },
                    tone: level.state == 'locked' ? UiTone.neutral : UiTone.brand,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // The one number that explains everything on this screen.
        explain,

        if (level.state == 'current' && standing.xpForNext != null) ...[
          const SizedBox(height: 16),
          Semantics(
            label: 'Progress through level ${level.number}',
            child: UiProgressBar(value: _percent),
          ),
          const SizedBox(height: 6),
          Text(
            '${fmtNum(standing.xpIntoLevel)} XP into this level · ${fmtNum(standing.xpToNext ?? 0)} to go',
            style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.ink500),
          ),
        ],

        const SizedBox(height: 16),
        if (level.state == 'done') ...[
          UiButton(
            label: 'Practise Level ${level.number} again',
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
