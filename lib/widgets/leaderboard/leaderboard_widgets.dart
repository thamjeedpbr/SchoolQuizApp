import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// One option on a pill row: what is sent, what is read, and (for scopes) the
/// emoji the board card wears.
class LeaderboardOption {
  const LeaderboardOption(this.value, this.label, [this.emoji = '']);
  final String value;
  final String label;
  final String emoji;
}

// ---------------------------------------------------------------------------
// LeaderboardTabs
// ---------------------------------------------------------------------------

/// A scrollable row of pill tabs - LeaderboardTabs.vue. Scrollable rather than
/// a dropdown: worth seeing at a glance, one tap to change. No scrollbar - the
/// half-cut pill at the edge already says there is more. The row bleeds to the
/// page edges (`-mx-4 px-4`).
class LeaderboardTabs extends StatelessWidget {
  const LeaderboardTabs({
    super.key,
    required this.options,
    required this.value,
    required this.label,
    required this.onChanged,
    this.bleed = 16,
  });

  final List<LeaderboardOption> options;
  final String value;
  final String label;
  final ValueChanged<String> onChanged;

  /// How far the row reaches past the column on each side.
  final double bleed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      child: LayoutBuilder(
        builder: (context, box) => SizedBox(
          height: 48,
          child: OverflowBox(
            maxWidth: box.maxWidth + bleed * 2,
            minWidth: box.maxWidth + bleed * 2,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: EdgeInsets.symmetric(horizontal: bleed),
              itemCount: options.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final option = options[i];
                final active = option.value == value;
                return Semantics(
                  selected: active,
                  button: true,
                  label: option.label,
                  child: ExcludeSemantics(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(option.value),
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: active ? AppColors.brand600 : AppColors.white,
                              borderRadius: AppRadii.pillBorder,
                              boxShadow: active ? AppShadows.lift : AppShadows.card,
                            ),
                            child: Text(
                              option.label,
                              style: AppText.body(
                                size: 14,
                                weight: FontWeight.w700,
                                color: active ? AppColors.white : AppColors.ink600,
                                height: 1.43,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardFilters
// ---------------------------------------------------------------------------

/// Who you are ranked against, and over what period - LeaderboardFilters.vue.
/// The exam is not a control: it is the child's own category, from the profile.
class LeaderboardFilters extends StatelessWidget {
  const LeaderboardFilters({
    super.key,
    required this.scopes,
    required this.periods,
    required this.scope,
    required this.period,
    required this.onScope,
    required this.onPeriod,
  });

  final List<LeaderboardOption> scopes;
  final List<LeaderboardOption> periods;
  final String scope;
  final String period;
  final ValueChanged<String> onScope;
  final ValueChanged<String> onPeriod;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LeaderboardTabs(options: scopes, value: scope, label: 'Who to rank against', onChanged: onScope),
        const SizedBox(height: 4), // gap-3 less the pills' 44px tap room
        LeaderboardTabs(options: periods, value: period, label: 'Time period', onChanged: onPeriod),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardRow
// ---------------------------------------------------------------------------

/// One place on a board. The top three get a medal; the child's own row is
/// highlighted - on a board of five hundred, finding yourself is the point.
class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({super.key, required this.entry, this.compact = false});
  final LeaderboardEntry entry;
  final bool compact;

  static const _medals = {1: '🥇', 2: '🥈', 3: '🥉'};

  @override
  Widget build(BuildContext context) {
    final medal = _medals[entry.rank];
    final s = entry.student;
    final sub = [
      if (s.grade != null) 'Class ${s.grade}',
      if (s.school != null && s.school!.isNotEmpty) s.school!,
    ].join(' · ');

    return Container(
      color: entry.isMe ? AppColors.brand50 : null,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 8 : 12),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Center(
              child: medal != null
                  ? Semantics(label: 'Rank ${entry.rank}', child: Emoji(medal, size: 20))
                  : Text(
                      '${entry.rank}',
                      style: AppText.display(size: 18, color: AppColors.ink400, height: 1.4),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          if (!compact) ...[
            UiAvatar(name: s.name, size: UiAvatarSize.sm),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: s.name,
                    style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink800),
                    children: [
                      if (entry.isMe)
                        TextSpan(
                          text: ' (you)',
                          style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.brand700),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: 12, color: AppColors.ink500),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmtNum(entry.points), style: AppText.display(size: 16, color: AppColors.ink900, height: 1.5)),
              Text('${entry.accuracy.round()}% right', style: AppText.body(size: 12, color: AppColors.ink500)),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardBoardCard
// ---------------------------------------------------------------------------

/// One board - LeaderboardBoardCard.vue. Fetches its own rows from the filters
/// it is given, shows the top few, and expands on request.
class LeaderboardBoardCard extends StatefulWidget {
  const LeaderboardBoardCard({
    super.key,
    required this.scope,
    required this.period,
    this.subjectId,
    this.examCategoryId,
    required this.title,
    required this.emoji,
    this.limit = 10,
  });

  final String scope;
  final String period;
  final int? subjectId;
  final int? examCategoryId;
  final String title;
  final String emoji;

  /// Places shown before "show all".
  final int limit;

  @override
  State<LeaderboardBoardCard> createState() => LeaderboardBoardCardState();
}

class LeaderboardBoardCardState extends State<LeaderboardBoardCard> {
  List<LeaderboardEntry> _entries = const [];
  int _total = 0;
  bool _loading = true;
  bool _expanded = false;

  /// True when the child has no school, district and so on - not an error.
  bool _unavailable = false;
  bool _failed = false;

  /// Drops a response that lands after the filters have moved on.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(LeaderboardBoardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope ||
        oldWidget.period != widget.period ||
        oldWidget.subjectId != widget.subjectId ||
        oldWidget.examCategoryId != widget.examCategoryId) {
      // A new board starts collapsed, and as a fresh card rather than old rows
      // under a new heading.
      _expanded = false;
      _entries = const [];
      _total = 0;
      load();
    }
  }

  Future<void> load({bool silent = false}) async {
    final id = ++_request;
    setState(() {
      if (!silent) _loading = true;
      _unavailable = false;
      _failed = false;
    });

    try {
      final page = await context.read<ApiClient>().list(
        'leaderboards',
        LeaderboardEntry.fromJson,
        query: {
          'scope': widget.scope,
          'period': widget.period,
          'subject_id': widget.subjectId,
          'exam_category_id': widget.examCategoryId,
          'per_page': _expanded ? 100 : widget.limit,
        },
      );
      if (!mounted || id != _request) return;
      setState(() {
        _entries = page.items;
        _total = page.meta.total;
      });
    } catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _entries = const [];
        if (e is ApiError && e.code == 'SCOPE_NOT_AVAILABLE') {
          _unavailable = true;
        } else {
          _failed = true;
        }
      });
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  Future<void> _showAll() async {
    _expanded = true;
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final myRank = _entries.where((e) => e.isMe).map((e) => e.rank).firstOrNull;
    const pad = EdgeInsets.fromLTRB(16, 0, 16, 24);

    Widget body;
    if (_loading) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            for (var n = 0; n < 6; n++) ...[
              if (n > 0) const SizedBox(height: 8),
              const UiSkeleton(height: 44),
            ],
          ],
        ),
      );
    } else if (_unavailable) {
      // No school means no school board. A prompt, not an error.
      body = Padding(
        padding: pad,
        child: UiEmptyState(
          emoji: '🏫',
          title: 'You are not on this board yet',
          description:
              'This board is for students with a school set. Add yours and you will appear on the school, sub-district and district boards.',
          child: UiButton(
            label: 'Add my school',
            size: UiButtonSize.sm,
            onPressed: () => openPath(context, '/app/profile'),
          ),
        ),
      );
    } else if (_failed) {
      body = Padding(
        padding: pad,
        child: UiEmptyState(
          emoji: '📡',
          title: 'Could not load this board',
          child: UiButton(
            label: 'Try again',
            size: UiButtonSize.sm,
            variant: UiButtonVariant.secondary,
            onPressed: load,
          ),
        ),
      );
    } else if (_entries.isEmpty) {
      body = Padding(
        padding: pad,
        child: UiEmptyState(
          emoji: '🌅',
          title: 'Nobody has scored here yet',
          description: 'Answer a few questions and you could be the first on this board.',
          child: UiButton(
            label: 'Answer a question',
            size: UiButtonSize.sm,
            onPressed: () => context.push('/app/play'),
          ),
        ),
      );
    } else {
      const divider = Divider(height: 1, thickness: 1, color: AppColors.ink100);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          divider,
          for (var i = 0; i < _entries.length; i++) ...[
            if (i > 0) divider,
            LeaderboardRow(key: ValueKey(_entries[i].student.id), entry: _entries[i]),
          ],
          if (!_expanded && _total > _entries.length) ...[
            divider,
            Semantics(
              button: true,
              child: InkWell(
                onTap: _showAll,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Text(
                    'Show all ${fmtNum(_total)}',
                    textAlign: TextAlign.center,
                    style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    }

    return UiCard(
      padded: false,
      child: ClipRRect(
        borderRadius: AppRadii.cardBorder,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  children: [
                    Emoji(widget.emoji, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(widget.title, style: AppText.display(size: 16, color: AppColors.ink900)),
                      ),
                    ),
                    if (myRank != null)
                      UiChip('You: #$myRank', tone: UiTone.brand)
                    else if (_total > 0)
                      UiChip('${fmtNum(_total)} ranked'),
                  ],
                ),
              ),
              body,
            ],
          ),
        ),
      ),
    );
  }
}
