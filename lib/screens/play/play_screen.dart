// Port of `pages/app/play.vue` - the loop the whole product is built around:
// one question, one answer, the next question.
//
// The button under the question does one of two things and says which: "Check
// my answer" before grading, "Next question" after. It is anchored to the
// bottom of the screen (above the keyboard for fill-in-the-blank) while long
// questions scroll behind it.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/api_client.dart';
import '../../config.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../services/features.dart';
import '../../services/play_modes.dart';
import '../../services/play_closed.dart';
import '../../services/sound.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/quiz/quiz.dart';
import '../../widgets/quiz/special_day.dart';
import '../../widgets/shared.dart';
import '../../widgets/subscription/subscription_required_prompt.dart';
import '../../widgets/ui/countdown.dart';
import '../../widgets/ui/ui.dart';
import 'play_source.dart';
import 'play_timers.dart';

/// `/app/play`. Every mode is read once from the query, so the screen remounts
/// on any query change - the web page's `key: route.fullPath`.
class PlayScreen extends StatelessWidget {
  const PlayScreen({super.key, required this.query});
  final Map<String, String> query;

  @override
  Widget build(BuildContext context) {
    final keyString = (query.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        .map((e) => '${e.key}=${e.value}')
        .join('&');
    return _PlayView(key: ValueKey('play?$keyString'), query: query);
  }
}

class _Checkpoint {
  const _Checkpoint({
    required this.correct,
    required this.answered,
    required this.total,
    required this.points,
    required this.timedOut,
    required this.secondsLeft,
    required this.marks,
    required this.rows,
    required this.badges,
    required this.level,
  });

  final int correct;

  /// How many of the set were actually answered - fewer, if the clock won.
  final int answered;
  final int total;
  final int points;
  final bool timedOut;

  /// Seconds still on the clock when the set was finished. Timed runs only.
  final int? secondsLeft;

  /// Right or wrong, in the order answered.
  final List<bool> marks;
  final List<SetRow> rows;
  final List<EarnedBadge> badges;

  /// The level reached during this set, if one was.
  final LevelRef? level;
}

class _PlayView extends StatefulWidget {
  const _PlayView({super.key, required this.query});
  final Map<String, String> query;

  @override
  State<_PlayView> createState() => _PlayViewState();
}

class _PlayViewState extends State<_PlayView> {
  /// The loop stops every five answers to say how those five went.
  static const _checkpointEvery = 5;

  /// A timed run puts one minute on each set of five.
  static const _setSeconds = 60;

  /// How long a timed verdict stays up before the next question arrives.
  static const _timedRevealMs = 2000;

  // --- The mode, read once from the query --------------------------------

  Map<String, String> get _q => widget.query;

  /// `?group_id=` runs a curated set instead of the endless feed.
  late final int? _groupId = _positive(_q['group_id']);

  /// `?daily=1` runs today's daily quiz.
  late final bool _daily = _q['daily'] == '1';

  /// `?level=N` replays a level already reached; `?fix_it=1` works through the
  /// Smart Revision; `?new=1` serves only recently added questions not tried yet.
  /// All are the ordinary feed with one more parameter.
  late final int? _replayLevel = _positive(_q['level']);
  late final bool _fixIt = _q['fix_it'] == '1';
  late final bool _newOnly = _q['new'] == '1';

  /// `?timed=1` - a run mode, not a filter.
  late final bool _timed = _q['timed'] == '1';

  late final int? _subjectId = _positive(_q['subject_id']);

  /// `?type=` is a real filter, honoured server-side. It titles the screen too.
  late final String? _typeFilter = (_q['type'] ?? '').isEmpty ? null : _q['type'];
  late final QuizTypeMeta? _requestedType = QuizTypes.byType(_typeFilter);

  static int? _positive(String? raw) {
    final n = int.tryParse(raw ?? '');
    return (n == null || n <= 0) ? null : n;
  }

  // --- The loop ------------------------------------------------------------

  late final PlaySource _feed;
  final AutoSubmit _auto = AutoSubmit(AppConfig.autoSubmitMs);
  final SetTimer _timer = SetTimer(_setSeconds);

  GroupFeedSource? get _groupFeed => switch (_feed) { final GroupFeedSource g => g, _ => null };
  DailyQuizSource? get _dailyFeed => switch (_feed) { final DailyQuizSource d => d, _ => null };

  AnswerPayload? _pending;

  /// Points earned in this sitting, and the burst that celebrates them.
  int _sessionPoints = 0;
  int _lastPoints = 0;
  final _burst = GlobalKey<QuizStarBurstState>();

  /// The full-screen "Level complete" moment. Never mid-set: the answer that
  /// crosses the threshold only remembers it, and the overlay opens when the
  /// set ends - the five-question summary, or the last question of a curated
  /// set or daily quiz. A level-up two questions in broke the set in half.
  bool _levelUpOpen = false;
  LevelRef? _levelReached;
  bool _levelUpPending = false;

  /// The badge-unlock moment: held for the end of the set like the level-up,
  /// and played after it when a set earned both.
  bool _badgeUnlockOpen = false;
  List<EarnedBadge> _badgesToUnlock = [];
  List<EarnedBadge> _badgesPending = [];

  bool get _celebrating => _levelUpOpen || _badgeUnlockOpen;

  /// What this set has earned, shown together once it ends.
  List<bool> _setMarks = [];
  List<SetRow> _setRows = [];
  List<EarnedBadge> _setBadges = [];
  LevelRef? _setLevel;

  Timer? _reveal;
  Timer? _nextDay;

  /// Non-null while the summary is on screen, which also pauses the feed.
  _Checkpoint? _checkpoint;

  /// This set's tally, reset when the child chooses to keep going.
  int _setAnswered = 0;
  int _setCorrect = 0;
  int _setPoints = 0;

  final _scroll = ScrollController();
  final _verdictKey = GlobalKey();
  final _keyFocus = FocusNode(debugLabel: 'play-keys');

  int? _lastQuestionId;
  bool _lockHandled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();

    final api = context.read<ApiClient>();
    final group = _groupId;
    _feed = group != null
        ? GroupFeedSource(api, group)
        : _daily
            ? DailyQuizSource(api)
            : FeedSource(
                api,
                timed: _timed,
                level: _replayLevel,
                fixIt: _fixIt,
                newOnly: _newOnly,
                examCategoryId: _positive(_q['exam_category_id']),
                difficulty: (_q['difficulty'] ?? '').isEmpty ? null : _q['difficulty'],
              );

    _feed.addListener(_onFeed);
    playAtRest = _atRest;
    _start();
  }

  Future<void> _start() async {
    await _feed.loadNext(_subjectId, _typeFilter);
    if (!mounted) return;
    _startSet();
  }

  @override
  void dispose() {
    announcePlayClosed();
    // Unless another quiz has already taken this one's place.
    if (playAtRest == _atRest) playAtRest = null;
    _clearReveal();
    _nextDay?.cancel();
    _feed
      ..removeListener(_onFeed)
      ..dispose();
    _auto.dispose();
    _timer.dispose();
    _scroll.dispose();
    _keyFocus.dispose();
    super.dispose();
  }

  void _onFeed() {
    if (!mounted) return;

    // A new question forgives an earlier "Wait", and starts with no answer.
    final id = _feed.question?.id;
    if (id != _lastQuestionId) {
      _lastQuestionId = id;
      _pending = null;
      _auto.reset();
    }

    // The backstop for a plan that does not include this way to play.
    final locked = _feed.locked;
    if (locked != null && !_lockHandled) {
      _lockHandled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Features.unlockPath(locked));
      });
    }

    // Behind the plans popup: no clock running on.
    if (_needsPlan) {
      _timer.stop();
      _auto.stop();
      _clearReveal();
    }

    setState(() {});
  }

  // --- Derived ---------------------------------------------------------------

  /// SUBSCRIPTION_REQUIRED: a lapsed account may play the daily quiz only.
  bool get _needsPlan => _feed.errorCode == 'SUBSCRIPTION_REQUIRED';

  bool get _graded => _feed.result != null;
  bool get _canSubmit => _pending != null && !_feed.submitting;

  bool get _autoSubmits => !_graded && _feed.question != null && _auto.supports(_feed.question!.type);

  /// See [playAtRest].
  bool _atRest() =>
      !_celebrating &&
      !_feed.loading &&
      (_checkpoint != null || _needsPlan || _feed.exhausted || (_dailyFeed?.unavailable ?? false));

  bool get _isSet => _groupFeed != null || _dailyFeed != null;

  ({int done, int total}) get _progress {
    final p = _feed.position;
    if (p != null) return p;
    return (done: _setAnswered, total: _checkpointEvery);
  }

  String get _title =>
      _groupFeed?.group?.name ??
      (_daily ? 'Daily Quiz' : null) ??
      (_replayLevel != null ? 'Level $_replayLevel replay' : null) ??
      (_fixIt ? 'Smart Revision' : null) ??
      (_newOnly ? 'New Questions' : null) ??
      (_timed ? 'Timed Quiz' : _requestedType?.title) ??
      'Practice';

  static String _num(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(1);

  bool _still() => Motion.reduced(context);

  // --- Actions ---------------------------------------------------------------

  void _onAnswerChange(AnswerPayload? value) {
    setState(() => _pending = value);

    // Choosing an option sends it (after AppConfig.autoSubmitMs). Only for
    // one-tap types - match and blanks are built over several interactions.
    if (value != null && _autoSubmits) {
      _auto.start(() => unawaited(_act()));
    } else {
      _auto.stop();
    }
  }

  Future<void> _act() async {
    _auto.stop();

    // The summary owns the screen while it is up.
    if (_checkpoint != null || _busy) return;

    if (_graded) {
      await _advance();
      return;
    }

    final answer = _pending;
    if (answer == null) return;

    _busy = true;
    try {
      await _feed.submit(answer);
    } finally {
      _busy = false;
    }
    if (!mounted) return;

    _celebrate();

    // A timed run moves on by itself, two seconds after the mark.
    if (_timed) {
      _clearReveal();
      _reveal = Timer(const Duration(milliseconds: _timedRevealMs), () => unawaited(_advance()));
      return;
    }

    await _revealVerdict();
  }

  /// On to the next question - by a tap, or by the timed run's own clock.
  Future<void> _advance() async {
    if (_busy || !mounted) return;
    _clearReveal();
    setState(() => _pending = null);

    // Five answers in: stop and say how they went. Not in a curated set or
    // the daily quiz, which have their own end.
    if (!_isSet && _setAnswered >= _checkpointEvery) {
      _stopSet(false);
      return;
    }

    _busy = true;
    try {
      await _feed.loadNext(_subjectId, _typeFilter);
    } finally {
      _busy = false;
    }
    if (!mounted) return;

    // Nothing left: no clock ticking behind the finish-line card. It is also
    // the end of the set - a curated set's or daily quiz's last question, or
    // the bank running dry mid-set - so a level held back for it opens now.
    if (_feed.exhausted) {
      _timer.stop();
      setState(_openCelebrations);
    }

    _scrollToTop();
  }

  /// The reward. Sound either way, stars only when they were right.
  void _celebrate() {
    final result = _feed.result;
    if (result == null) return;

    setState(() {
      _setAnswered += 1;
      _setMarks = [..._setMarks, result.isCorrect];
      _setRows = [
        ..._setRows,
        SetRow(subjectId: _feed.question?.subjectId, correct: result.isCorrect, points: result.pointsAwarded),
      ];
      for (final badge in result.badgesEarned) {
        if (_setBadges.any((b) => b.id == badge.id)) continue;
        _setBadges = [..._setBadges, badge];
        _badgesPending = [..._badgesPending, badge];
      }

      if (result.isCorrect) {
        _lastPoints = result.pointsAwarded;
        _sessionPoints += result.pointsAwarded;
        _setCorrect += 1;
        _setPoints += result.pointsAwarded;
      }

      // Held for the end of the set - see [_levelUpOpen].
      if (result.levelUp) {
        _levelReached = result.level;
        _setLevel = result.level;
        _levelUpPending = true;
        _rememberStage(result.level);
      }
    });

    final sound = context.read<Sound>();
    if (result.isCorrect) {
      sound.correct();
      HapticFeedback.lightImpact();
      WidgetsBinding.instance.addPostFrameCallback((_) => _burst.currentState?.play());
    } else {
      sound.wrong();
      HapticFeedback.mediumImpact();
    }
  }

  /// "Keep going": clear the summary, start a fresh set, serve the next one.
  Future<void> _resume() async {
    setState(() {
      _checkpoint = null;
      _clearSet();
    });

    await _feed.loadNext(_subjectId, _typeFilter);
    if (!mounted) return;
    _startSet();
    _scrollToTop();
  }

  /// So the journey map has somewhere to walk them on from, even when they
  /// level up before ever opening it.
  void _rememberStage(LevelRef? level) {
    final prefs = context.read<SharedPreferences>();
    final key = lastStageKey(context.read<AuthStore>().student?.id);
    if (level != null && level.number > 1 && prefs.getInt(key) == null) prefs.setInt(key, level.number - 1);
  }

  void _clearSet() {
    _setAnswered = 0;
    _setCorrect = 0;
    _setPoints = 0;
    _setMarks = [];
    _setRows = [];
    _setBadges = [];
    _setLevel = null;
  }

  /// At midnight the next five open by themselves, on a screen left open.
  ///
  /// Asked again, less and less often, when the server says it is not tomorrow
  /// yet - a phone whose clock runs fast reaches zero early.
  Future<void> _openNextDay([int attempt = 0]) async {
    final daily = _dailyFeed;
    if (daily == null || !mounted || !_feed.exhausted) return;

    if (await daily.openNextDay()) {
      if (!mounted) return;
      setState(() {
        _clearSet();
        _sessionPoints = 0;
      });
      _scrollToTop();
      return;
    }
    if (!mounted) return;

    final seconds = attempt >= 5 ? 60 : 3 * (1 << attempt);
    _nextDay?.cancel();
    _nextDay = Timer(Duration(seconds: seconds), () => unawaited(_openNextDay(attempt + 1)));
  }

  /// A minute on the clock - only once a question is actually on screen.
  void _startSet() {
    if (!_timed || _isSet || _feed.question == null) return;
    _timer.start(() => _stopSet(true));
  }

  /// End the set and show the summary - because the fifth answer landed, or
  /// because the clock ran out. One function, so the two never disagree.
  void _stopSet(bool timedOut) {
    if (!mounted) return;
    final secondsLeft = _timed ? _timer.remaining : null;

    _timer.stop();
    _auto.stop();
    _clearReveal();

    setState(() {
      _pending = null;
      _checkpoint = _Checkpoint(
        correct: _setCorrect,
        answered: _setAnswered,
        total: _checkpointEvery,
        points: _setPoints,
        timedOut: timedOut,
        secondsLeft: secondsLeft,
        marks: _setMarks,
        rows: _setRows,
        badges: _setBadges,
        level: _setLevel,
      );

      _openCelebrations();
    });

    _scrollToTop();
  }

  void _clearReveal() {
    _reveal?.cancel();
    _reveal = null;
  }

  /// Bring the result into view: on a long question the explanation lands
  /// below the fold, and the explanation is the part that teaches.
  Future<void> _revealVerdict() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final ctx = _verdictKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    await Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: Motion.of(context, Motion.enter),
      curve: Motion.standard,
    );
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_still()) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(0, duration: Motion.enter, curve: Motion.standard);
      }
    });
  }

  /// The set is over: play what it has been holding - the level, then the
  /// badges. Call inside setState.
  void _openCelebrations() {
    if (_levelUpPending) {
      _levelUpPending = false;
      _levelUpOpen = true;
    } else if (_badgesPending.isNotEmpty) {
      _badgesToUnlock = _badgesPending;
      _badgesPending = [];
      _badgeUnlockOpen = true;
    }
  }

  void _closeCelebration() => setState(() {
        if (_levelUpOpen) {
          _levelUpOpen = false;
          _openCelebrations();
        } else {
          _badgeUnlockOpen = false;
        }
      });

  void _back() => context.canPop() ? context.pop() : context.go('/app');

  void _home() => context.go('/app');

  /// Another `/app/play` - replaces this one, so back still leads where it did.
  void _replay(String to) => context.pushReplacement(to);

  /// Enter submits and then advances - for a hardware keyboard.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final enter = key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter;

    if (_celebrating) {
      if (key == LogicalKeyboardKey.escape || enter) {
        _closeCelebration();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (!enter) return KeyEventResult.ignored;

    if (_checkpoint != null) {
      unawaited(_resume());
      return KeyEventResult.handled;
    }

    if (_canSubmit || _graded) {
      unawaited(_act());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // --- Build -----------------------------------------------------------------

  bool get _showQuestion =>
      _checkpoint == null &&
      !_needsPlan &&
      !_feed.loading &&
      !(_dailyFeed?.unavailable ?? false) &&
      !_feed.exhausted &&
      _feed.question != null;

  @override
  Widget build(BuildContext context) {
    final sound = context.watch<Sound>();

    return PopScope(
      canPop: !_celebrating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _celebrating) _closeCelebration();
      },
      child: Focus(
        focusNode: _keyFocus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: AppColors.page,
          body: Stack(
            children: [
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 672),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _content(sound),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_showQuestion) _actionBar(context),
                  ],
                ),
              ),

              // Full-screen, pointer-transparent celebration.
              Positioned.fill(child: QuizStarBurst(key: _burst, points: _lastPoints)),

              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: Motion.of(context, Motion.pop),
                  switchInCurve: Curves.ease,
                  switchOutCurve: Curves.ease,
                  child: _levelUpOpen
                      ? QuizLevelUp(key: const ValueKey('level-up'), reached: _levelReached, onClose: _closeCelebration)
                      : _badgeUnlockOpen
                          ? QuizBadgeUnlock(
                              key: const ValueKey('badge-unlock'),
                              badges: _badgesToUnlock,
                              onClose: _closeCelebration,
                            )
                          : const SizedBox.shrink(key: ValueKey('no-celebration')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(Sound sound) {
    final progress = _progress;
    final daily = _dailyFeed?.quiz;

    return [
      QuizPlayHeader(
        title: _title,
        done: progress.done,
        total: progress.total,
        points: _sessionPoints,
        soundOn: sound.enabled,
        onToggleSound: sound.toggle,
        onBack: _back,
      ),

      // Only while a question is actually up.
      if (_timed && _checkpoint == null && !_needsPlan && !_feed.exhausted && _feed.question != null)
        ListenableBuilder(
          listenable: _timer,
          builder: (_, _) => QuizSetTimer(remaining: _timer.remaining, fraction: _timer.fraction, urgent: _timer.urgent),
        ),

      // The reason to play today's set rather than the feed.
      if (daily != null && !_feed.exhausted)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.accent300.withValues(alpha: 0.4),
              borderRadius: AppRadii.pillBorder,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Emoji('⚡', size: 14),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${_num(daily.pointsMultiplier)}× points today · one try per question',
                    textAlign: TextAlign.center,
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink900),
                  ),
                ),
              ],
            ),
          ),
        ),

      // Replay, Smart Revision and new questions are detours: say so, and keep the way back one tap away.
      if ((_replayLevel != null || _fixIt || _newOnly) && !_feed.exhausted)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
            decoration: BoxDecoration(color: AppColors.brand100, borderRadius: AppRadii.pillBorder),
            child: Row(
              children: [
                UiIcon(
                  _fixIt
                      ? 'smart-revision'
                      : _newOnly
                          ? 'new-questions'
                          : 'replay',
                  size: 32,
                  fallback: Emoji(
                    _fixIt
                        ? '🧠'
                        : _newOnly
                            ? '🆕'
                            : '🔁',
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _fixIt
                        ? 'Revising your tricky questions'
                        : _newOnly
                            ? 'Just added · extra XP'
                            : 'Level $_replayLevel again',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.brand800),
                  ),
                ),
                const SizedBox(width: 12),
                UiButton(
                  label: 'Back to my level',
                  variant: UiButtonVariant.white,
                  size: UiButtonSize.sm,
                  onPressed: () => _replay('/app/play'),
                ),
              ],
            ),
          ),
        ),

      if (_feed.error != null && !_needsPlan)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: UiAlert(_feed.error, tone: UiAlertTone.error),
        ),

      _main(),
    ];
  }

  Widget _buttons(List<Widget> buttons) =>
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: buttons);

  Widget _main() {
    final checkpoint = _checkpoint;
    final group = _groupFeed?.group;
    final daily = _dailyFeed?.quiz;

    // The five-question summary, above every other state: a deliberate stop.
    if (checkpoint != null) {
      return QuizCheckpoint(
        correct: checkpoint.correct,
        answered: checkpoint.answered,
        total: checkpoint.total,
        points: checkpoint.points,
        timedOut: checkpoint.timedOut,
        secondsLeft: checkpoint.secondsLeft,
        marks: checkpoint.marks,
        rows: checkpoint.rows,
        badges: checkpoint.badges,
        level: checkpoint.level,
        onContinue: () => unawaited(_resume()),
        onBreak: _home,
        onRevise: () => _replay('/app/play?fix_it=1'),
      );
    }

    // The popup says it first; this is what is left behind it, so closing the
    // popup is never a dead end.
    if (_needsPlan) {
      return UiCard(
        child: UiEmptyState(
          emoji: '🎟️',
          title: 'Subscribe to keep playing',
          description:
              'Without a plan you get one Daily Quiz a day. A plan unlocks every question, level and quiz.',
          child: _buttons([
            UiButton(label: 'See plans', onPressed: () => openPath(context, subscriptionPath)),
            UiButton(label: 'Back to home', variant: UiButtonVariant.secondary, onPressed: _home),
          ]),
        ),
      );
    }

    // Loading, shaped like a question so nothing jumps when it lands.
    if (_feed.loading) {
      return const UiCard(
        child: Column(
          children: [
            UiSkeleton(height: 24),
            SizedBox(height: 16),
            UiSkeleton(height: 40),
            SizedBox(height: 16),
            UiSkeleton(height: 56, radius: AppRadii.card),
            SizedBox(height: 16),
            UiSkeleton(height: 56, radius: AppRadii.card),
            SizedBox(height: 16),
            UiSkeleton(height: 56, radius: AppRadii.card),
          ],
        ),
      );
    }

    // No daily quiz for this child today - not an error they can fix.
    if (_dailyFeed?.unavailable ?? false) {
      return UiCard(
        child: UiEmptyState(
          emoji: '📅',
          title: 'No daily quiz today',
          description: 'There are no questions for your class yet. Keep practising in the meantime.',
          child: UiButton(label: 'Practise now', onPressed: () => _replay('/app/play')),
        ),
      );
    }

    // Today's quiz is done: the score, and when the next one opens.
    if (_feed.exhausted && daily != null) {
      return UiCard(
        child: Column(
          children: [
            const Emoji('🏆', size: 48),
            const SizedBox(height: 12),
            Text('Daily quiz done!', textAlign: TextAlign.center, style: AppText.display(size: AppText.xl2)),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'You got '),
                TextSpan(
                  text: '${daily.correct} of ${daily.total}',
                  style: AppText.body(size: AppText.base, weight: FontWeight.w800, color: AppColors.ink900),
                ),
                const TextSpan(text: ' right today.'),
              ]),
              textAlign: TextAlign.center,
              style: AppText.body(size: AppText.base, color: AppColors.ink500),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.accent300.withValues(alpha: 0.4),
                borderRadius: AppRadii.pillBorder,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Emoji('⭐', size: 16),
                  const SizedBox(width: 8),
                  Text('${fmtNum(daily.pointsEarned)} points', style: AppText.display(size: AppText.lg)),
                  const SizedBox(width: 8),
                  Text(
                    '(${_num(daily.pointsMultiplier)}× bonus)',
                    style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink600),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: QuizSetRewards(level: _setLevel, badges: _setBadges),
            ),
            const SizedBox(height: 20),
            _NextQuizCountdown(
              key: ValueKey(daily.nextQuizAt),
              endsAt: daily.nextQuizAt,
              onEnded: () => unawaited(_openNextDay()),
            ),
            const SizedBox(height: 24),
            _buttons([
              UiButton(label: 'Back to home', onPressed: _home),
              UiButton(label: 'Keep practising', variant: UiButtonVariant.secondary, onPressed: () => _replay('/app/play')),
            ]),
          ],
        ),
      );
    }

    // Five of a special day done: how they went, and the next five.
    if (_feed.exhausted && group?.report != null) {
      return SpecialDaySetDone(
        group: group!,
        marks: _setMarks,
        points: _setPoints,
        level: _setLevel,
        badges: _setBadges,
        onNext: () => unawaited(_resume()),
        // Usually opened from the day's own page; a link can land here directly.
        onReport: () => context.canPop() ? context.pop() : context.go('/app/quizzes/${group.id}'),
      );
    }

    // A finished set says so, rather than "you have answered everything".
    if (_feed.exhausted && group != null) {
      return UiCard(
        child: UiEmptyState(
          emoji: '🏁',
          title: 'Set finished',
          description:
              'You have answered everything in ${group.name}. These will not be asked again — the ones you got wrong come back in your ordinary practice when they are due.',
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 384),
                child: QuizSetRewards(level: _setLevel, badges: _setBadges, topGap: 0),
              ),
              if (_setLevel != null || _setBadges.isNotEmpty) const SizedBox(height: 20),
              _buttons([
                UiButton(label: 'Back to home', onPressed: _home),
                UiButton(label: 'Keep practising', variant: UiButtonVariant.secondary, onPressed: () => _replay('/app/play')),
              ]),
            ],
          ),
        ),
      );
    }

    // A replayed level, Smart Revision or the new questions, with nothing left to give.
    if (_feed.exhausted && (_replayLevel != null || _fixIt || _newOnly)) {
      return UiCard(
        child: UiEmptyState(
          emoji: _fixIt || _newOnly ? '🎉' : '🏁',
          title: _fixIt
              ? 'Your Smart Revision is all done'
              : _newOnly
                  ? 'All the new questions are done'
                  : 'Nothing to practise on Level $_replayLevel',
          description: _fixIt
              ? 'Every missed and wrong question is fixed. New mistakes will land here - nothing to worry about.'
              : _newOnly
                  ? 'You have tried every new question. Look for the 🆕 sign on your journey when more arrive.'
                  : 'There are no questions on this level to practise right now. Carry on from your own level.',
          child: _buttons([
            UiButton(label: 'Back to my level', onPressed: () => _replay('/app/play')),
            UiButton(label: 'My journey', variant: UiButtonVariant.secondary, onPressed: () => context.go('/app/journey')),
          ]),
        ),
      );
    }

    // The choices made on the setup screen have run out: offer others.
    if (_feed.exhausted && _timed) {
      return UiCard(
        child: UiEmptyState(
          emoji: '⏱️',
          title: 'No more questions for these choices',
          description: 'You have done all of these for now. The ones you got wrong come back when they are due.',
          child: _buttons([
            UiButton(
              label: 'Choose again',
              onPressed: () => context.canPop() ? context.pop() : context.go('/app/timed'),
            ),
            UiButton(label: 'Back to home', variant: UiButtonVariant.secondary, onPressed: _home),
          ]),
        ),
      );
    }

    // Nothing left. A finish line, not a failure - named by the filter that
    // emptied the pool.
    if (_feed.exhausted) {
      final type = _requestedType;
      return UiCard(
        child: UiEmptyState(
          emoji: '🏁',
          title: type != null ? 'No ${type.title.toLowerCase()} left just now' : 'You have answered everything available',
          description: type != null
              ? 'You have done all of these for your class. The ones you got wrong come back when they are due — try another quiz type in the meantime.'
              : 'You have done every question here for now. The ones you got wrong come back when they are due.',
          child: _buttons([
            if (type != null)
              UiButton(
                label: 'Try any question type',
                onPressed: () => _replay(_subjectId != null ? '/app/play?subject_id=$_subjectId' : '/app/play'),
              ),
            UiButton(
              label: 'Back to home',
              variant: type != null ? UiButtonVariant.secondary : UiButtonVariant.primary,
              onPressed: _home,
            ),
          ]),
        ),
      );
    }

    final question = _feed.question;
    if (question == null) {
      // A failed first load: the alert above says why; offer another go.
      if (_feed.error == null) return const SizedBox.shrink();
      return Center(
        child: UiButton(
          label: 'Try again',
          variant: UiButtonVariant.secondary,
          onPressed: () => unawaited(_start()),
        ),
      );
    }

    final result = _feed.result;
    final multiplier = daily?.pointsMultiplier ?? 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The passage stays reachable while answering, collapsed.
        if (group != null && ((group.referenceText ?? '').isNotEmpty || (group.videoUrl ?? '').isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: QuizGroupContent(group: group, collapsible: true),
          ),

        QuizQuestionCard(
          key: ValueKey('card-${question.id}'),
          body: question.body,
          difficulty: question.difficulty,
          image: question.image,
          points: question.points > 0 ? _num(question.points * multiplier) : null,
          isNew: question.isNew,
          footer: result == null
              ? null
              : KeyedSubtree(
                  key: _verdictKey,
                  // A timed run gets the mark and nothing else: there is no
                  // time to read an explanation before the screen moves on.
                  child: _timed
                      ? QuizFlashVerdict(isCorrect: result.isCorrect, points: result.pointsAwarded)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            QuizVerdict(
                              isCorrect: result.isCorrect,
                              explanation: result.explanation,
                              points: result.pointsAwarded,
                              xp: result.xpAwarded,
                              attempt: result.attempt,
                              scored: result.scored,
                            ),
                            _ReportLink(question: question),
                          ],
                        ),
                ),
          child: QuizAnswerPanel(
            key: ValueKey('panel-${question.id}'),
            question: question,
            result: result,
            disabled: _feed.submitting,
            onChange: _onAnswerChange,
          ),
        ),
      ],
    );
  }

  /// The action, anchored to the bottom - above the keyboard when one is up.
  Widget _actionBar(BuildContext context) {
    final bottom = math.max(16.0, MediaQuery.paddingOf(context).bottom);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // A fade to transparency that softens the bottom of the scrolling area.
        Positioned(
          left: 0,
          right: 0,
          top: -32,
          height: 32,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [AppColors.page, AppColors.page.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
        Container(
          color: AppColors.page,
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 672),
              child: ListenableBuilder(
                listenable: _auto,
                builder: (context, _) {
                  final counting = _autoSubmits && _auto.running;

                  final Widget main;
                  if (counting) {
                    main = QuizAutoSubmitBar(progress: _auto.progress, onCancel: _auto.cancel);
                  } else if (_timed && _graded) {
                    // No button once a timed answer is in: the run moves on by itself.
                    main = Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Next question…',
                          textAlign: TextAlign.center,
                          style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink500),
                        ),
                      ),
                    );
                  } else {
                    main = UiButton(
                      label: _graded ? 'Next question' : 'Check my answer',
                      size: UiButtonSize.lg,
                      block: true,
                      disabled: !_graded && !_canSubmit,
                      loading: _feed.submitting,
                      onPressed: () => unawaited(_act()),
                    );
                  }

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      main,
                      if (!_graded && _pending == null && !counting) ...[
                        const SizedBox(height: 6),
                        Text(
                          _autoSubmits ? 'Tap an answer — it sends on its own.' : 'Choose an answer to carry on.',
                          textAlign: TextAlign.center,
                          style: AppText.body(size: AppText.base, color: AppColors.ink500),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}


/// "Something wrong with this question?" - opens the help desk with the
/// question attached, so an editor sees exactly which one.
class _ReportLink extends StatelessWidget {
  const _ReportLink({required this.question});

  final FeedQuestion question;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => context.push(Uri(path: '/app/help/new', queryParameters: {
            'question_id': '${question.id}',
            'subject_id': '${question.subjectId}',
            'category': SupportCategory.questionError,
          }).toString()),
          style: TextButton.styleFrom(foregroundColor: AppColors.ink500, visualDensity: VisualDensity.compact),
          icon: const Icon(Icons.flag_outlined, size: 16),
          label: Text(
            'Something wrong with this question?',
            style: AppText.body(size: AppText.base, weight: FontWeight.w600, color: AppColors.ink500),
          ),
        ),
      ),
    );
  }
}

/// Time until the next daily set opens, at 12 midnight.
class _NextQuizCountdown extends StatelessWidget {
  const _NextQuizCountdown({super.key, required this.endsAt, required this.onEnded});
  final String endsAt;
  final VoidCallback onEnded;

  @override
  Widget build(BuildContext context) {
    final note = AppText.body(size: AppText.sm, color: AppColors.ink500);

    return Countdown(
      endsAt: endsAt,
      onEnded: onEnded,
      builder: (context, left) {
        if (left == Duration.zero) {
          return Text('Getting your new quiz ready…', textAlign: TextAlign.center, style: note);
        }

        return Column(
          children: [
            Text('Next quiz opens in', style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink600)),
            const SizedBox(height: 4),
            Semantics(
              label: '${left.inHours} hours and ${left.inMinutes % 60} minutes',
              excludeSemantics: true,
              child: Text(
                '${twoDigits(left.inHours)}:${twoDigits(left.inMinutes % 60)}:${twoDigits(left.inSeconds % 60)}',
                style: AppText.display(size: AppText.xl3, color: AppColors.brand700),
              ),
            ),
            const SizedBox(height: 4),
            Text('Five new questions at 12 midnight!', textAlign: TextAlign.center, style: note),
          ],
        );
      },
    );
  }
}
