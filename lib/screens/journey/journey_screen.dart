import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../services/features.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/journey/journey_level_sheet.dart';
import '../../widgets/journey/journey_map.dart';
import '../../widgets/shared.dart';
import '../../widgets/ui/ui.dart';

/// The whole road, end to end - the port of pages/app/journey.vue.
///
/// The other progress screens answer "how am I doing" with numbers. This one
/// answers "how far have I come, and how far is left" with a picture. One
/// screen, one question, one call (`me/journey`), plus the Smart Revision count.
class JourneyScreen extends StatefulWidget {
  const JourneyScreen({super.key});

  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  final _scroll = ScrollController();
  final _mapKey = GlobalKey();

  Journey? _journey;
  bool _loading = true;
  bool _failed = false;
  FixItCounts? _fixIt;
  bool _scrolled = false;

  /// The last stage this child was seen on, on this device. Only the map's walk
  /// reads it: lose it and the map simply opens where the child is.
  late final SharedPreferences _prefs = context.read<SharedPreferences>();
  late final String _stageKey = lastStageKey(context.read<AuthStore>().student?.id);
  late final int? _walkFrom = _prefs.getInt(_stageKey);

  @override
  void initState() {
    super.initState();
    _loadFixIt();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final data = await context.read<ApiClient>().get('me/journey');
      if (!mounted) return;
      setState(() {
        _journey = Journey.fromJson(asMap(data) ?? const {});
        _failed = false;
      });
      _scrollToCurrent();
    } catch (e) {
      // A plan that lapsed since the account was read: the plans page, not an error.
      if (mounted && Features.followLock(context, e)) return;
      if (mounted && !silent) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The Smart Revision count. Decoration on this screen, never a reason to show
  /// an error - and not asked for at all when the plan has no revision.
  Future<void> _loadFixIt() async {
    if (!context.read<Features>().has(Feature.review)) return;

    try {
      final data = await context.read<ApiClient>().get('me/fix-it');
      if (mounted) setState(() => _fixIt = FixItCounts.fromJson(asMap(data)));
    } catch (_) {
      if (mounted) setState(() => _fixIt = null);
    }
  }

  /// Back from playing: the counts on this screen have moved.
  void _recount() {
    if (mounted) _refresh();
  }

  Future<void> _refresh() => Future.wait([_loadFixIt(), _load(silent: true)]);

  /// Open the map where the child is standing: glide their milestone to the
  /// middle of the screen while the road draws itself in, unless it is already
  /// comfortably in view. A jump instead when the device asked for less motion.
  void _scrollToCurrent() {
    if (_scrolled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final journey = _journey;
      final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || journey == null || box == null || !_scroll.hasClients) return;
      _scrolled = true;

      final screen = MediaQuery.sizeOf(context).height;
      final y = box.localToGlobal(Offset(0, JourneyMap.yOf(JourneyMap.startIndex(journey.levels, _walkFrom)))).dy;
      // In the middle band already: nothing to do.
      if (y >= screen * 0.2 && y <= screen * 0.7) return;

      final target = (_scroll.offset + y - screen / 2).clamp(0.0, _scroll.position.maxScrollExtent);
      if (MediaQuery.of(context).disableAnimations) {
        _scroll.jumpTo(target);
        return;
      }
      // A beat first, so the eye catches the road starting to draw.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!mounted || !_scroll.hasClients) return;
      final distance = (target - _scroll.offset).abs();
      _scroll.animateTo(
        target,
        duration: Duration(milliseconds: (700 + distance * 0.35).clamp(700, 1400).round()),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  /// Keep the milestone the child is walking to in the middle of the screen.
  void _follow(double y) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scroll.hasClients) return;
    final top = box.localToGlobal(Offset(0, y)).dy;
    final target = _scroll.offset + top - MediaQuery.sizeOf(context).height / 2;
    _scroll.animateTo(
      target.clamp(0.0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final journey = _journey;

    // Drawn when there is something in it, and - like every locked tile -
    // drawn with a padlock when the plan does not include revision.
    final fixItLocked = !features.has(Feature.review);
    final showFixIt = journey != null && !_failed && (fixItLocked || (_fixIt?.total ?? 0) > 0);

    return Stack(
      children: [
        AppPage(
          controller: _scroll,
          onRefresh: _refresh,
          children: [
            const SizedBox(height: 8),
            AppHeroHeader(
              title: 'My Learning Journey',
              subtitle: 'Learn · Grow · Achieve',
              child: journey == null ? null : _HeroLevel(journey: journey),
            ),
            const SizedBox(height: 20),
            if (_loading && journey == null) ...[
              const UiSkeleton(height: 64, radius: AppRadii.card),
              const SizedBox(height: 16),
              const UiSkeleton(height: 416, radius: AppRadii.card),
            ] else if (_failed)
              const UiAlert('We could not load your journey. Check your connection and try again.', tone: UiAlertTone.error)
            else if (journey != null) ...[
              if (journey.newQuestions > 0) ...[
                _NewQuestionsBanner(
                  count: journey.newQuestions,
                  onTap: () async {
                    await context.push('/app/play?new=1');
                    _recount();
                  },
                ),
                const SizedBox(height: 20),
              ],
              if (journey.levels.isNotEmpty)
                // A phone-shaped thing on any screen: a centred column.
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: JourneyMap(
                      key: _mapKey,
                      levels: journey.levels,
                      student: context.watch<AuthStore>().student,
                      walkFrom: _walkFrom,
                      onStep: _follow,
                      onArrived: (level) => _prefs.setInt(_stageKey, level),
                      onSelect: (level) =>
                          showJourneyLevelSheet(context, level, journey.level, onReturn: _recount),
                    ),
                  ),
                )
              else
                UiCard(
                  child: UiEmptyState(
                    emoji: '🗺️',
                    title: 'No levels yet',
                    description:
                        'The journey has not been set up yet. Answer a few questions - your XP is counting either way.',
                    child: UiButton(label: 'Answer a question', onPressed: () => context.push('/app/play')),
                  ),
                ),
            ],
            // Room under the map for the floating Smart Revision button.
            if (showFixIt) const SizedBox(height: 72),
          ],
        ),
        if (showFixIt)
          Positioned(
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            child: _FixItButton(locked: fixItLocked, total: _fixIt?.total ?? 0),
          ),
      ],
    );
  }
}

class _HeroLevel extends StatelessWidget {
  const _HeroLevel({required this.journey});
  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.white.withValues(alpha: 0.75);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Level ${journey.level.number}',
                  style: AppText.display(size: 16, color: AppColors.white),
                  children: [
                    if (journey.level.title != null)
                      TextSpan(
                        text: ' · ${journey.level.title}',
                        style: AppText.body(size: 14, weight: FontWeight.w700, color: muted),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '⚡ ${fmtNum(journey.xpTotal)} XP',
              style: AppText.body(size: 12, weight: FontWeight.w700, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // This level only: the road has no end, so there is no whole to be a share of.
        UiProgressBar(
          value: journey.level.percent,
          tone: UiBarTone.white,
          track: AppColors.white.withValues(alpha: 0.25),
        ),
        const SizedBox(height: 6),
        Text(
          '${fmtNum(journey.level.xpToNext)} XP to Level ${journey.level.number + 1}',
          style: AppText.body(size: 12, weight: FontWeight.w700, color: muted),
        ),
      ],
    );
  }
}

/// Something new since they were last here, and a reason to try it now.
class _NewQuestionsBanner extends StatelessWidget {
  const _NewQuestionsBanner({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = '${fmtNum(count)} new ${count == 1 ? 'question' : 'questions'}!';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 448),
        child: Semantics(
          button: true,
          label: '$title Right first time earns extra XP. Play',
          child: ExcludeSemantics(
            child: Pressable(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.accent400,
                  borderRadius: AppRadii.cardBorder,
                  boxShadow: AppShadows.card,
                ),
                child: Row(
                  children: [
                    const Emoji('🆕', size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppText.display(size: 16, color: AppColors.ink900)),
                          Text(
                            'Right first time earns extra XP',
                            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink900),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('Play →', style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink900)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The floating Smart Revision button: pink because it is the thing to tap, the
/// count gold because it is a pile of points still waiting to be earned.
class _FixItButton extends StatelessWidget {
  const _FixItButton({required this.locked, required this.total});
  final bool locked;
  final int total;

  @override
  Widget build(BuildContext context) {
    // `animate-pop-in`: 280ms on the web's bounce - scale .94 -> 1, up 6px,
    // fading in through the same curve.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 280),
      builder: (_, v, child) {
        final k = kPopEase.transform(v);
        return Opacity(
          opacity: k.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - k)),
            child: Transform.scale(scale: 0.94 + 0.06 * k, child: child),
          ),
        );
      },
      child: Semantics(
        button: true,
        label: locked ? 'Smart Revision: unlock with a plan' : 'Smart Revision: $total questions to revise',
        child: ExcludeSemantics(
          child: Pressable(
            onTap: () => locked
                ? openPath(context, Features.unlockPath(Feature.review))
                : context.push('/app/play?fix_it=1'),
            child: Container(
              height: 56,
              padding: const EdgeInsets.only(left: 8, right: 20),
              decoration: BoxDecoration(
                color: AppColors.pink500,
                borderRadius: AppRadii.pillBorder,
                boxShadow: AppShadows.lift,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                    child: const Emoji('🧠', size: 20),
                  ),
                  const SizedBox(width: 8),
                  Text('Smart Revision', style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.white)),
                  const SizedBox(width: 8),
                  if (locked)
                    const UiLockBadge(small: true)
                  else
                    Container(
                      height: 24,
                      constraints: const BoxConstraints(minWidth: 24),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.accent400, borderRadius: AppRadii.pillBorder),
                      child: Text(
                        '$total',
                        style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.ink900),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
