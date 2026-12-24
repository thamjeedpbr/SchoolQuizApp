import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../models/topper.dart';
import '../../router.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../dashboard/topper_certificate.dart';
import '../ui/ui.dart';
import '../../services/features.dart';

/// One filter choice: what is sent, what is read, and the artwork it wears
/// (the emoji shows if that is missing).
class LeaderboardOption {
  const LeaderboardOption(this.value, this.label, [this.emoji = '', this.icon = '']);
  final String value;
  final String label;
  final String emoji;

  /// Basename in `assets/icons/`.
  final String icon;
}

// ---------------------------------------------------------------------------
// LeaderboardFilterButton + sheet
// ---------------------------------------------------------------------------

/// The one control above the board: what it is showing, said as a sentence
/// ("State · All time"), and a tap to change it. The choices themselves live in
/// a bottom sheet - the board, not the controls, is what the screen is for.
class LeaderboardFilterButton extends StatelessWidget {
  const LeaderboardFilterButton({super.key, required this.summary, required this.onTap});

  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Filter: $summary. Change who you are ranked against and the time period.',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.only(left: 6, right: 16),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.pillBorder,
              boxShadow: AppShadows.card,
            ),
            child: Row(
              children: [
                const UiIcon(
                  'filter',
                  size: 44,
                  fallback: Icon(Icons.tune_rounded, size: 20, color: AppColors.brand700),
                ),
                const SizedBox(width: 12),
                Text('Filter', style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.ink900)),
                const SizedBox(width: 10),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.of(context, Motion.base),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Text(
                      summary,
                      key: ValueKey(summary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: AppColors.ink500),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the filter sheet. Resolves to the chosen (scope, period), or null when
/// it was closed without choosing.
Future<(String, String)?> showLeaderboardFilterSheet(
  BuildContext context, {
  required List<LeaderboardOption> scopes,
  required List<LeaderboardOption> periods,
  required String scope,
  required String period,
  String defaultScope = RankScope.state,
  String defaultPeriod = RankPeriod.allTime,
}) {
  return showUiSheet<(String, String)>(
    context,
    title: 'Choose a board',
    builder: (sheet) => _FilterSheetBody(
      scopes: scopes,
      periods: periods,
      scope: scope,
      period: period,
      defaultScope: defaultScope,
      defaultPeriod: defaultPeriod,
    ),
  );
}

class _FilterSheetBody extends StatefulWidget {
  const _FilterSheetBody({
    required this.scopes,
    required this.periods,
    required this.scope,
    required this.period,
    required this.defaultScope,
    required this.defaultPeriod,
  });

  /// What "Reset" goes back to.
  final String defaultScope;
  final String defaultPeriod;

  final List<LeaderboardOption> scopes;
  final List<LeaderboardOption> periods;
  final String scope;
  final String period;

  @override
  State<_FilterSheetBody> createState() => _FilterSheetBodyState();
}

class _FilterSheetBodyState extends State<_FilterSheetBody> {
  late String _scope = widget.scope;
  late String _period = widget.period;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FilterGroup(
          label: 'Who to rank against',
          options: widget.scopes,
          value: _scope,
          onChanged: (v) => setState(() => _scope = v),
        ),
        const SizedBox(height: 20),
        _FilterGroup(
          label: 'Time period',
          options: widget.periods,
          value: _period,
          onChanged: (v) => setState(() => _period = v),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            UiButton(
              label: 'Reset',
              variant: UiButtonVariant.ghost,
              disabled: _scope == widget.defaultScope && _period == widget.defaultPeriod,
              onPressed: () => setState(() {
                _scope = widget.defaultScope;
                _period = widget.defaultPeriod;
              }),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: UiButton(
                label: 'Show this board',
                size: UiButtonSize.lg,
                block: true,
                onPressed: () => Navigator.of(context).pop((_scope, _period)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A labelled 2-column grid of big choice tiles - one tap each, no scrolling.
class _FilterGroup extends StatelessWidget {
  const _FilterGroup({required this.label, required this.options, required this.value, required this.onChanged});

  final String label;
  final List<LeaderboardOption> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < options.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      rows.add(Row(
        children: [
          Expanded(child: _tile(context, options[i])),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < options.length ? _tile(context, options[i + 1]) : const SizedBox()),
        ],
      ));
    }

    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.ink500, height: 1.2),
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, LeaderboardOption option) {
    final active = option.value == value;
    return Semantics(
      button: true,
      selected: active,
      label: option.label,
      child: ExcludeSemantics(
        child: Pressable(
          onTap: () => onChanged(option.value),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            curve: Motion.standard,
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: active ? AppColors.brand600 : AppColors.brand50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: active ? AppColors.brand600 : AppColors.brand100, width: 2),
              boxShadow: active ? AppShadows.lift : null,
            ),
            child: Row(
              children: [
                if (option.emoji.isNotEmpty) ...[
                  UiIcon(option.icon, size: 32, fallback: Emoji(option.emoji, size: 20)),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      size: 14,
                      weight: FontWeight.w700,
                      color: active ? AppColors.white : AppColors.ink800,
                    ),
                  ),
                ),
                if (active) const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardPodium
// ---------------------------------------------------------------------------

/// The top three on a stage: 2nd - 1st - 3rd, each on a pedestal as tall as
/// their place. Pedestals rise one after another (third, second, then first,
/// so the winner lands last), and the avatars drop onto them.
class LeaderboardPodium extends StatelessWidget {
  const LeaderboardPodium({super.key, required this.entries, required this.intro});

  /// The first rows of the board, in rank order. One or two is fine.
  final List<LeaderboardEntry> entries;

  /// 0..1 through the entrance; 1 when animations are off.
  final Animation<double> intro;

  @override
  Widget build(BuildContext context) {
    LeaderboardEntry? at(int i) => i < entries.length ? entries[i] : null;

    // Visual order 2-1-3, each with its own pedestal and entrance slot.
    final slots = [
      (entry: at(1), place: 2, height: 78.0, start: 0.18),
      (entry: at(0), place: 1, height: 108.0, start: 0.36),
      (entry: at(2), place: 3, height: 58.0, start: 0.0),
    ];

    return RepaintBoundary(
      child: SizedBox(
        height: 300,
        child: AnimatedBuilder(
          animation: intro,
          builder: (context, _) {
            final t = intro.value;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final s in slots)
                  Expanded(
                    child: s.entry == null
                        ? _EmptyPlace(
                            place: s.place,
                            pedestal: s.height,
                            rise: segment(t, s.start, s.start + 0.36, Curves.easeOutBack),
                          )
                        : _PodiumPlace(
                            entry: s.entry!,
                            place: s.place,
                            pedestal: s.height,
                            rise: segment(t, s.start, s.start + 0.36, Curves.easeOutBack),
                            land: segment(t, s.start + 0.24, s.start + 0.56, Curves.easeOutBack),
                            crown: segment(t, s.start + 0.46, s.start + 0.64, Motion.bounce),
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A step nobody stands on yet: an invitation, not a gap.
class _EmptyPlace extends StatelessWidget {
  const _EmptyPlace({required this.place, required this.pedestal, required this.rise});

  final int place;
  final double pedestal;
  final double rise;

  @override
  Widget build(BuildContext context) {
    final size = place == 1 ? 64.0 : 48.0;
    final faint = AppColors.white.withValues(alpha: 0.7);

    return Semantics(
      label: 'Place $place: could be you',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white.withValues(alpha: 0.5), width: 2),
                ),
                child: Text('?', style: AppText.display(size: 20, color: faint)),
              ),
              const SizedBox(height: 8),
              Text('Could be you!', textAlign: TextAlign.center, style: AppText.body(size: 12, weight: FontWeight.w700, color: faint)),
              const SizedBox(height: 8),
              ClipRect(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: rise.clamp(0.0, 1.08),
                  child: Container(
                    height: pedestal,
                    width: double.infinity,
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.35),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                    child: Text('$place', style: AppText.display(size: 24, color: AppColors.white)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PodiumPlace extends StatelessWidget {
  const _PodiumPlace({
    required this.entry,
    required this.place,
    required this.pedestal,
    required this.rise,
    required this.land,
    required this.crown,
  });

  final LeaderboardEntry entry;
  final int place;
  final double pedestal;

  /// 0..1 (with overshoot) - how far the pedestal has grown.
  final double rise;

  /// 0..1 (with overshoot) - the avatar dropping into place.
  final double land;

  /// 0..1 (with overshoot) - the crown and the medal landing on the avatar.
  final double crown;

  static const _medals = {1: '🥇', 2: '🥈', 3: '🥉'};

  @override
  Widget build(BuildContext context) {
    final first = place == 1;
    final avatarSize = first ? 72.0 : 56.0;
    final s = entry.student;

    final avatar = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: avatarSize,
          height: avatarSize,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Gold for the winner; white for the others; a brand ring for you.
            gradient: first ? AppGradients.warm : null,
            color: first ? null : (entry.isMe ? AppColors.brand200 : AppColors.white),
            boxShadow: AppShadows.lift,
          ),
          child: FittedBox(
            child: UiAvatar(name: s.name, src: s.avatar, size: UiAvatarSize.lg, ring: false),
          ),
        ),
        // The crown drops on at a tilt and straightens; the medal pops.
        if (first)
          Positioned(
            top: -26 - 18 * (1 - crown),
            child: Transform.rotate(
              angle: deg(-24 * (1 - crown)),
              child: Transform.scale(scale: crown, child: const Emoji('👑', size: 26)),
            ),
          ),
        Positioned(
          right: -6,
          bottom: -6,
          child: Transform.scale(scale: crown, child: Emoji(_medals[place]!, size: 20)),
        ),
      ],
    );

    final (Color step, Color number) = switch (place) {
      1 => (AppColors.accent400, AppColors.ink900),
      2 => (AppColors.brand400, AppColors.white),
      _ => (AppColors.brand500, AppColors.white),
    };

    return Semantics(
      label: 'Place $place: ${s.name}${entry.isMe ? ' (you)' : ''}, ${fmtNum(entry.points)} points',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Opacity(
                opacity: land.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, -24 * (1 - land)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      avatar,
                      const SizedBox(height: 14),
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppText.body(size: 13, weight: FontWeight.w800, color: AppColors.white, height: 1.25),
                      ),
                      const SizedBox(height: 4),
                      if (entry.isMe)
                        const Padding(padding: EdgeInsets.only(bottom: 4), child: _YouPill()),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.brand900.withValues(alpha: 0.35),
                          borderRadius: AppRadii.pillBorder,
                        ),
                        child: Text(
                          '⭐ ${fmtNum(entry.points)}',
                          maxLines: 1,
                          style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.accent300),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              // The pedestal grows up from the floor.
              ClipRect(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: rise.clamp(0.0, 1.08),
                  child: Container(
                    height: pedestal,
                    width: double.infinity,
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      color: step,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    ),
                    child: Text('$place', style: AppText.display(size: 30, color: number, height: 1.1)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardRow
// ---------------------------------------------------------------------------

/// One place below the podium. The child's own row is highlighted - on a board
/// of five hundred, finding yourself is the point.
class LeaderboardRow extends StatelessWidget {
  const LeaderboardRow({super.key, required this.entry, this.onCertificate});
  final LeaderboardEntry entry;

  /// Set on the child's own row when a certificate is on offer for this board.
  final VoidCallback? onCertificate;

  @override
  Widget build(BuildContext context) {
    final s = entry.student;
    final me = entry.isMe;
    final sub = [
      if (s.grade != null) 'Class ${s.grade}',
      if (s.school != null && s.school!.isNotEmpty) s.school!,
    ].join(' · ');

    final row = Semantics(
      label: 'Rank ${entry.rank}: ${s.name}${me ? ' (you)' : ''}, ${fmtNum(entry.points)} points',
      child: ExcludeSemantics(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: me ? AppColors.brand50 : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: me ? AppColors.brand400 : AppColors.ink100, width: me ? 2 : 1),
            boxShadow: me ? AppShadows.lift : null,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: me ? AppColors.pink500 : AppColors.brand50),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '${entry.rank}',
                      style: AppText.display(size: 15, color: me ? AppColors.white : AppColors.brand700, height: 1),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              UiAvatar(name: s.name, src: s.avatar, size: UiAvatarSize.sm, ring: false),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            s.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: 15, weight: FontWeight.w700, color: AppColors.ink800),
                          ),
                        ),
                        if (me) ...[const SizedBox(width: 6), const _YouPill()],
                      ],
                    ),
                    if (sub.isNotEmpty)
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: AppText.xs, color: AppColors.ink500),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('⭐ ${fmtNum(entry.points)}', style: AppText.display(size: 16, color: AppColors.ink900, height: 1.4)),
                  Text('${entry.accuracy.round()}% right', style: AppText.body(size: AppText.xs, color: AppColors.ink500)),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final certificate = onCertificate;
    if (certificate == null) return row;

    // Outside the row's own Semantics, which would swallow the button.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Align(
            alignment: Alignment.centerLeft,
            child: LeaderboardCertificateButton(onPressed: certificate),
          ),
        ),
      ],
    );
  }
}

/// The "YOU" beside the child's own name, on every part of a board.
class _YouPill extends StatelessWidget {
  const _YouPill({this.color = AppColors.pink500});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: AppRadii.pillBorder),
        child: Text('YOU', style: AppText.body(size: AppText.xs, weight: FontWeight.w800, color: AppColors.white, height: 1.3)),
      );
}

/// "🏆 Certificate", the small pink pill on the child's own place.
class LeaderboardCertificateButton extends StatelessWidget {
  const LeaderboardCertificateButton({super.key, required this.onPressed, this.label = 'Certificate'});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
        button: true,
        label: 'Get your certificate',
        excludeSemantics: true,
        onTap: onPressed,
        // The 4px above and below belong to the button: a 44px target.
        child: Pressable(
          onTap: onPressed,
          child: Container(
            height: 36,
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.pink500,
              borderRadius: AppRadii.pillBorder,
              boxShadow: AppShadows.lift,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const UiIcon('certificate', size: 24, fallback: Emoji('🏆', size: 13)),
                const SizedBox(width: 6),
                Text(label, style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.white)),
              ],
            ),
          ),
        ),
    );
  }
}

/// The certificate sheet for the child's own place on one board.
void showBoardCertificate(BuildContext context, TopperTitle title) {
  final student = context.read<AuthStore>().student;
  showTopperCertificate(
    context,
    name: student?.name ?? '',
    titles: [title],
    school: student?.school?.nameEn ?? student?.schoolNameOther,
    gender: student?.gender,
    exam: student?.examCategory?.code,
  );
}

// ---------------------------------------------------------------------------
// LeaderboardYouCard
// ---------------------------------------------------------------------------

/// The child is not among the rows on screen. [standing] null: not ranked on
/// this board at all.
class LeaderboardOutside {
  const LeaderboardOutside(this.standing);
  final RankStanding? standing;
}

/// Where the child stands when they are not in the rows on screen - pinned at
/// the bottom so "where am I?" never needs a scroll.
class LeaderboardYouCard extends StatelessWidget {
  const LeaderboardYouCard({super.key, required this.outside, this.student, this.onCertificate});

  final LeaderboardOutside outside;
  final Student? student;

  /// Set when a certificate is on offer for this board.
  final VoidCallback? onCertificate;

  @override
  Widget build(BuildContext context) {
    final st = outside.standing;
    final name = student?.name ?? 'You';

    final card = Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.brand600,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.6), width: 2),
        boxShadow: AppShadows.lift,
      ),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 44),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.pink500, borderRadius: AppRadii.pillBorder),
            child: Text(
              st == null ? '–' : '#${fmtNum(st.rank)}',
              style: AppText.display(size: 16, color: AppColors.white, height: 1),
            ),
          ),
          const SizedBox(width: 10),
          UiAvatar(name: name, src: student?.avatar, gender: student?.gender, size: UiAvatarSize.sm),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 15, weight: FontWeight.w700, color: AppColors.white, height: 1.25),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _YouPill(color: AppColors.white.withValues(alpha: 0.2)),
                  ],
                ),
                Text(
                  st == null
                      ? 'Not on this board yet - answer to join!'
                      : '${ordinal(st.rank)}${st.outOf != null ? ' of ${fmtNum(st.outOf!)}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.white.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (st != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('⭐ ${fmtNum(st.points)}',
                    style: AppText.display(size: 16, color: AppColors.white, height: 1.2)),
                if (onCertificate != null) LeaderboardCertificateButton(onPressed: onCertificate!),
              ],
            )
          else
            UiButton(label: 'Play', size: UiButtonSize.sm, onPressed: () => context.push('/app/play')),
        ],
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: onCertificate != null,
      label: st == null ? 'You are not on this board yet' : 'Your place: ${st.rank}, ${fmtNum(st.points)} points',
      child: Entrance(
        duration: Motion.enter,
        builder: (k, child) => Opacity(
          opacity: k.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 28 * (1 - k)), child: child),
        ),
        child: card,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LeaderboardBoardCard
// ---------------------------------------------------------------------------

/// One board. Fetches its own rows from the filters it is given: the top three
/// on a podium, the rest of the top ten as rows - never more, and no "show
/// all". When the child is not among the rows (11th, 200th) it says so through
/// [onOutside], from the board's own `meta.me`, so the screen can pin a "You"
/// card where it is always visible.
class LeaderboardBoardCard extends StatefulWidget {
  const LeaderboardBoardCard({
    super.key,
    required this.scope,
    required this.period,
    this.subjectId,
    this.examCategoryId,
    this.title,
    required this.icon,
    required this.emoji,
    this.limit = 10,
    this.onOutside,
    this.onFreshness,
    this.onCertificate,
  });

  final String scope;
  final String period;
  final int? subjectId;
  final int? examCategoryId;
  /// Left out where the screen already names the board just above the card:
  /// the heading is then only the count, and the podium sits higher.
  final String? title;

  /// Artwork in `assets/icons/`; [emoji] shows if it is missing.
  final String icon;
  final String emoji;

  /// Places listed. The API never sends more than ten, and neither does this.
  final int limit;

  /// Called after every load: null whenever the child is on screen, or the
  /// board has nothing to show. Never called synchronously from a build.
  final ValueChanged<LeaderboardOutside?>? onOutside;

  /// Called after every successful load with when the board's ranks were
  /// worked out, for [LeaderboardFreshnessNote].
  final ValueChanged<LeaderboardFreshness>? onFreshness;

  /// The child's certificate for this board, at any rank; null when they are
  /// not on it or certificates are switched off.
  final ValueChanged<TopperTitle?>? onCertificate;

  @override
  State<LeaderboardBoardCard> createState() => LeaderboardBoardCardState();
}

class LeaderboardBoardCardState extends State<LeaderboardBoardCard> with SingleTickerProviderStateMixin {
  List<LeaderboardEntry> _entries = const [];
  int _total = 0;
  bool _loading = true;

  /// True when the child has no school, district and so on - not an error.
  bool _unavailable = false;
  bool _failed = false;

  TopperTitle? _certificate;

  /// Drops a response that lands after the filters have moved on.
  int _request = 0;

  /// One clock for the whole entrance: podium, then rows.
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LeaderboardBoardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope ||
        oldWidget.period != widget.period ||
        oldWidget.subjectId != widget.subjectId ||
        oldWidget.examCategoryId != widget.examCategoryId) {
      // A new board starts as a fresh card rather than old rows under a new
      // heading.
      _entries = const [];
      _total = 0;
      _certificate = null;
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

    final api = context.read<ApiClient>();
    final query = <String, Object?>{
      'scope': widget.scope,
      'period': widget.period,
      'subject_id': widget.subjectId,
      'exam_category_id': widget.examCategoryId,
    };

    // Settled on its own: a board without a certificate is still a board.
    unawaited(_loadCertificate(api, query, id));

    try {
      final page = await api.list(
        'leaderboards',
        LeaderboardEntry.fromJson,
        query: {...query, 'per_page': widget.limit},
      );
      if (!mounted || id != _request) return;
      final animate = !silent && !Motion.reduced(context);
      setState(() {
        _entries = page.items.take(widget.limit).toList();
        _total = asIntOrNull(page.meta.extra['out_of']) ?? page.meta.total;
        _loading = false;
      });
      widget.onFreshness?.call(
        LeaderboardFreshness(updatedAt: page.meta.updatedAt, nextUpdateAt: page.meta.nextUpdateAt),
      );
      if (animate) {
        _intro.forward(from: 0);
      } else {
        _intro.value = 1;
      }
      await _findMe(api, query, id, page.meta);
    } catch (e) {
      if (!mounted || id != _request) return;
      // The plan lapsed while the board was open: the plans page instead.
      if (Features.followLock(context, e)) return;
      setState(() {
        _entries = const [];
        if (e is ApiError && e.code == 'SCOPE_NOT_AVAILABLE') {
          _unavailable = true;
        } else {
          _failed = true;
        }
      });
      widget.onOutside?.call(null);
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  Future<void> _loadCertificate(ApiClient api, Map<String, Object?> query, int id) async {
    TopperTitle? title;
    try {
      final data = asMap(asMap(await api.get('me/certificate', query: query))?['title']);
      title = data == null ? null : TopperTitle.fromJson(data);
    } catch (_) {
      title = null;
    }
    if (!mounted || id != _request) return;
    setState(() => _certificate = title);
    widget.onCertificate?.call(title);
  }

  /// The child is not in the rows: the board says where they stand in `meta.me`
  /// (null: not on it). Only an API older than the ten-place cap sends no `me`,
  /// and then their standing on this board is asked for separately.
  Future<void> _findMe(ApiClient api, Map<String, Object?> query, int id, ApiMeta meta) async {
    if (_entries.isEmpty || _entries.any((e) => e.isMe)) {
      widget.onOutside?.call(null);
      return;
    }
    if (meta.extra.containsKey('me')) {
      final me = asMap(meta.extra['me']);
      widget.onOutside?.call(LeaderboardOutside(
        me == null ? null : RankStanding.fromJson({...me, 'out_of': _total}),
      ));
      return;
    }
    RankStanding? standing;
    try {
      final data = asMap(await api.get('me/rank', query: query));
      standing = data == null ? null : MyRanks.fromJson(data).ranks[widget.scope];
    } catch (_) {
      standing = null;
    }
    if (!mounted || id != _request) return;
    widget.onOutside?.call(LeaderboardOutside(standing));
  }

  @override
  Widget build(BuildContext context) {
    // Board found and has rows: the stage and the list.
    if (!_loading && !_unavailable && !_failed && _entries.isNotEmpty) {
      return _board(_entries.where((e) => e.isMe).map((e) => e.rank).firstOrNull ?? _certificate?.rank);
    }

    const pad = EdgeInsets.fromLTRB(16, 0, 16, 24);
    Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            UiSkeleton(height: 200, radius: AppRadii.card),
            SizedBox(height: 8),
            UiSkeleton(height: 52, radius: 16),
            SizedBox(height: 8),
            UiSkeleton(height: 52, radius: 16),
            SizedBox(height: 8),
            UiSkeleton(height: 52, radius: 16),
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
    } else {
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
    }

    return UiCard(
      padded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_heading(onDark: false, myRank: null), body],
      ),
    );
  }

  Widget _heading({required bool onDark, required int? myRank}) {
    final pill = myRank != null
        ? _pill('You: #$myRank', onDark)
        : (_total > 0 ? _pill('${fmtNum(_total)} ranked', onDark) : null);
    final title = widget.title;

    if (title == null) {
      if (pill == null) return const SizedBox(height: 12);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Align(alignment: Alignment.centerRight, child: pill),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          UiIcon(widget.icon, size: 44, fallback: Emoji(widget.emoji, size: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: AppText.display(size: 17, color: onDark ? AppColors.white : AppColors.ink900),
              ),
            ),
          ),
          ?pill,
        ],
      ),
    );
  }

  Widget _pill(String text, bool onDark) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: onDark ? AppColors.white.withValues(alpha: 0.18) : AppColors.brand100,
          borderRadius: AppRadii.pillBorder,
        ),
        child: Text(
          text,
          style: AppText.body(size: 12, weight: FontWeight.w700, color: onDark ? AppColors.white : AppColors.brand700),
        ),
      );

  Widget _board(int? myRank) {
    final top = _entries.take(3).toList();
    final rest = _entries.skip(3).toList();

    return UiCard(
      padded: false,
      child: ClipRRect(
        borderRadius: AppRadii.cardBorder,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The stage: flat brand purple, the podium standing on it.
              ColoredBox(
                color: AppColors.brand600,
                child: Stack(
                  children: [
                    Positioned(top: -40, right: -30, child: _bloom(140)),
                    Positioned(bottom: 10, left: -40, child: _bloom(110)),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _heading(onDark: true, myRank: myRank),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: LeaderboardPodium(entries: top, intro: _intro),
                        ),
                        // On the podium there is no row to carry the button.
                        if (_certificate != null && top.any((e) => e.isMe))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                              child: LeaderboardCertificateButton(
                                label: 'Get my certificate',
                                onPressed: () => showBoardCertificate(context, _certificate!),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (rest.isNotEmpty) const SizedBox(height: 8),
              for (var i = 0; i < rest.length; i++)
                _RowEntrance(
                  key: ValueKey(rest[i].student.id),
                  intro: _intro,
                  // Rows follow the podium a beat apart.
                  start: 0.45 + i * 0.045,
                  child: LeaderboardRow(
                    entry: rest[i],
                    onCertificate: rest[i].isMe && _certificate != null
                        ? () => showBoardCertificate(context, _certificate!)
                        : null,
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bloom(double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.white.withValues(alpha: 0.08)),
        ),
      );
}

/// A row sliding up into place on the board's shared intro clock.
class _RowEntrance extends StatelessWidget {
  const _RowEntrance({super.key, required this.intro, required this.start, required this.child});

  final Animation<double> intro;
  final double start;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: intro,
      child: child,
      builder: (_, child) {
        final k = segment(intro.value, start, start + 0.3, Curves.easeOutCubic);
        if (k >= 1) return child!;
        return Opacity(
          opacity: k,
          child: Transform.translate(offset: Offset(0, 16 * (1 - k)), child: child),
        );
      },
    );
  }
}
