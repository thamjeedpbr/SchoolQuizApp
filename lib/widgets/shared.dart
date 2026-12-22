// Widgets used by more than one screen group: SubjectMark, StudentSwitcher,
// QuizGroupContent and LeaderboardFreshnessNote.

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../state/auth_store.dart';
import '../theme/tokens.dart';
import 'ui/ui.dart';

/// `1234` -> `1,234`, as `toLocaleString()` does on the web.
String fmtNum(num n) => NumberFormat.decimalPattern('en_IN').format(n);

/// The friendly message from any error, for an alert.
String errorText(Object e, [String fallback = 'Something went wrong.']) => e is ApiError ? e.message : fallback;

// ---------------------------------------------------------------------------
// SubjectMark
// ---------------------------------------------------------------------------

/// A subject's mark: the uploaded picture, else the bundled artwork for its
/// code, else a coloured letter tile.
class SubjectMark extends StatelessWidget {
  const SubjectMark({super.key, required this.subject, this.size = 40, this.radius = 12, this.toneBg, this.toneFg});
  final Subject subject;
  final double size;
  final double radius;
  final Color? toneBg;
  final Color? toneFg;

  static const _swatches = <(Color, Color)>[
    (AppColors.brand500, AppColors.white),
    (AppColors.info500, AppColors.white),
    (AppColors.accent400, AppColors.ink900),
    (AppColors.pink500, AppColors.white),
    (AppColors.teal500, AppColors.white),
    (AppColors.brand700, AppColors.white),
  ];

  @override
  Widget build(BuildContext context) {
    if (subject.iconUrl != null && subject.iconUrl!.isNotEmpty) {
      return ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: CachedNetworkImage(imageUrl: subject.iconUrl!, width: size, height: size, fit: BoxFit.contain),
        ),
      );
    }

    final sw = _swatches[subject.id.abs() % _swatches.length];
    final bg = toneBg ?? sw.$1;
    final fg = toneFg ?? sw.$2;
    final name = subject.name.trim();
    final mark = subject.icon ?? (name.isEmpty ? '?' : name.characters.first.toUpperCase());
    final artwork = 'subject-${subject.code.toLowerCase().replaceAll('_', '-')}';

    return UiIcon(
      artwork,
      size: size,
      fallback: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius)),
        child: Text(mark, style: AppText.display(size: 18, color: fg)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// StudentSwitcher
// ---------------------------------------------------------------------------

/// The acting child's face - and, on an account with several children, the
/// way to switch who is answering (a new token bound to them).
class StudentSwitcher extends StatelessWidget {
  const StudentSwitcher({super.key, this.small = false});
  final bool small;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final student = auth.student;
    final size = small ? UiAvatarSize.sm : UiAvatarSize.md;

    if (!auth.hasSeveralChildren) {
      return UiAvatar(name: student?.name ?? '?', gender: student?.gender, size: size);
    }

    return Semantics(
      button: true,
      label: 'Answering as ${student?.name}. Switch student.',
      child: Pressable(
        scale: 0.95,
        onTap: () => showUiSheet<void>(context, title: 'Who is answering?', builder: (_) => const _SwitchSheet()),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white,
                border: Border.all(color: AppColors.brand500, width: 2),
              ),
              child: UiAvatar(name: student?.name ?? '?', gender: student?.gender, size: size, ring: false),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(color: AppColors.brand600, shape: BoxShape.circle, boxShadow: AppShadows.card),
                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchSheet extends StatefulWidget {
  const _SwitchSheet();

  @override
  State<_SwitchSheet> createState() => _SwitchSheetState();
}

class _SwitchSheetState extends State<_SwitchSheet> {
  int? _switching;
  String? _error;

  /// Which plan each child is on, read when the sheet opens.
  Map<int, ChildPlan> _plans = const {};

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    try {
      final rows = asList(await context.read<ApiClient>().get('subscriptions'), ChildPlan.fromJson);
      if (mounted) setState(() => _plans = {for (final r in rows) r.studentId: r});
    } catch (_) {
      // A missing plan line is not worth an error on a chooser.
    }
  }

  Future<void> _choose(Student next) async {
    final auth = context.read<AuthStore>();
    if (next.id == auth.student?.id) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _switching = next.id;
      _error = null;
    });

    try {
      await context.read<AuthService>().switchStudent(next.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, 'Could not switch student.'));
    } finally {
      if (mounted) setState(() => _switching = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: UiAlert(_error, tone: UiAlertTone.error)),
        for (final child in auth.students)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pressable(
              enabled: _switching == null,
              onTap: () => _choose(child),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: child.id == auth.student?.id ? AppColors.brand50 : AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: child.id == auth.student?.id ? AppColors.brand500 : AppColors.ink200,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    UiAvatar(name: child.name, gender: child.gender, size: UiAvatarSize.sm),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(child.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(size: 15, weight: FontWeight.w700, color: AppColors.ink900)),
                          Text(
                            'Class ${child.grade?.number ?? '—'} · ${child.mediumPreference == 'ml' ? 'Malayalam' : 'English'} · ${fmtNum(child.progress.pointsTotal)} points',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: 12, color: AppColors.ink500),
                          ),
                          if (_plans[child.id] case final plan?)
                            Text(
                              plan.line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(
                                size: 12,
                                weight: FontWeight.w600,
                                color: plan.isEntitled ? AppColors.brand700 : AppColors.wrong700,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_switching == child.id)
                      const UiSpinner(size: 16)
                    else if (child.id == auth.student?.id)
                      const UiChip('Now', tone: UiTone.brand),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.go('/app/profile');
            },
            child: Text('Manage students', style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700)),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// QuizGroupContent
// ---------------------------------------------------------------------------

/// What to read or watch before a curated set's questions: a passage, or a
/// YouTube video played inside the app. [collapsible] folds it under a
/// "Read again" / "Watch again" toggle, as on the answering screen.
class QuizGroupContent extends StatefulWidget {
  const QuizGroupContent({super.key, required this.group, this.collapsible = false});
  final QuestionGroupDetail group;
  final bool collapsible;

  /// The YouTube embed for a watch/share/embed link, or null.
  static String? embedUrl(String? raw) {
    if (raw == null) return null;
    final url = Uri.tryParse(raw);
    if (url == null) return null;
    String? id = url.queryParameters['v'];
    if (id == null && url.host.contains('youtu.be')) id = url.pathSegments.firstOrNull;
    if (id == null && url.path.startsWith('/embed/')) id = url.path.substring(7);
    if (id == null && url.path.startsWith('/shorts/')) id = url.path.substring(8);
    return (id == null || id.isEmpty) ? null : 'https://www.youtube-nocookie.com/embed/$id?playsinline=1&rel=0';
  }

  @override
  State<QuizGroupContent> createState() => _QuizGroupContentState();
}

class _QuizGroupContentState extends State<QuizGroupContent> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final embed = QuizGroupContent.embedUrl(g.videoUrl);

    final body = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (g.videoUrl != null)
            if (embed != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(aspectRatio: 16 / 9, child: _YouTubeEmbed(url: embed)),
              )
            else
              UiAlert(
                null,
                tone: UiAlertTone.warning,
                child: GestureDetector(
                  onTap: () => launchUrl(Uri.parse(g.videoUrl!), mode: LaunchMode.externalApplication),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(
                      text: 'Open the video',
                      style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.accent600)
                          .copyWith(decoration: TextDecoration.underline),
                    ),
                    TextSpan(text: ' — it could not be played inside the app.', style: AppText.body(size: 14, color: AppColors.accent600)),
                  ])),
                ),
              ),
          if (g.videoUrl != null && g.referenceText != null) const SizedBox(height: 12),
          if (g.photos.isNotEmpty) ...[
            QuizPhotoCarousel(photos: g.photos),
            if (g.referenceText != null) const SizedBox(height: 16),
          ],
          if (g.referenceText != null)
            SelectableText(g.referenceText!, style: AppText.body(size: 17, color: AppColors.ink800, height: 1.65)),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadii.cardBorder,
        border: Border.all(color: AppColors.ink100),
      ),
      clipBehavior: Clip.antiAlias,
      child: !widget.collapsible
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.type == 'watch_and_answer' ? '🎬 Watch again' : '📖 Read again',
                            style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _open ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.brand700),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: _open
                      ? DecoratedBox(
                          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                          child: body,
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ),
    );
  }
}

/// A "Read & quiz" set's photos, above the passage: one is just a picture,
/// several swipe sideways with arrows and dots.
class QuizPhotoCarousel extends StatefulWidget {
  const QuizPhotoCarousel({super.key, required this.photos});
  final List<String> photos;

  @override
  State<QuizPhotoCarousel> createState() => _QuizPhotoCarouselState();
}

class _QuizPhotoCarouselState extends State<QuizPhotoCarousel> {
  final _pages = PageController();
  int _current = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int index) {
    final target = index.clamp(0, widget.photos.length - 1);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(target);
    } else {
      _pages.animateToPage(target, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  Widget _arrow({required bool next}) {
    final hidden = next ? _current == widget.photos.length - 1 : _current == 0;
    if (hidden) return const SizedBox.shrink();

    return Positioned(
      left: next ? null : 4,
      right: next ? 4 : null,
      top: 0,
      bottom: 0,
      child: Center(
        child: IconButton(
          tooltip: next ? 'Next photo' : 'Previous photo',
          onPressed: () => _go(_current + (next ? 1 : -1)),
          style: IconButton.styleFrom(backgroundColor: AppColors.white.withValues(alpha: 0.9)),
          icon: Icon(next ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, color: AppColors.ink800),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final many = photos.length > 1;

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: AppColors.ink100,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pages,
                    itemCount: photos.length,
                    onPageChanged: (i) => setState(() => _current = i),
                    itemBuilder: (_, i) => Semantics(
                      image: true,
                      label: many ? 'Photo ${i + 1} of ${photos.length}' : 'Photo for this passage',
                      child: CachedNetworkImage(
                        imageUrl: photos[i],
                        fit: BoxFit.contain,
                        placeholder: (_, _) => const Center(child: UiSpinner()),
                        errorWidget: (_, _, _) =>
                            const Icon(Icons.image_not_supported_outlined, color: AppColors.ink400),
                      ),
                    ),
                  ),
                  if (many) ...[_arrow(next: false), _arrow(next: true)],
                ],
              ),
            ),
          ),
        ),
        if (many)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < photos.length; i++)
                Semantics(
                  button: true,
                  selected: i == _current,
                  label: 'Show photo ${i + 1}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _go(i),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(3, 8, 3, 8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == _current ? 20 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _current ? AppColors.brand500 : AppColors.ink200,
                          borderRadius: AppRadii.pillBorder,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _YouTubeEmbed extends StatefulWidget {
  const _YouTubeEmbed({required this.url});
  final String url;

  @override
  State<_YouTubeEmbed> createState() => _YouTubeEmbedState();
}

class _YouTubeEmbedState extends State<_YouTubeEmbed> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(AppColors.ink900)
    ..setNavigationDelegate(NavigationDelegate(
      // Anything that tries to leave the embed opens outside the app.
      onNavigationRequest: (req) {
        if (req.url.contains('youtube-nocookie.com/embed') || req.url.startsWith('about:')) {
          return NavigationDecision.navigate;
        }
        launchUrl(Uri.parse(req.url), mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      },
    ))
    ..loadHtmlString(
      '<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">'
      '<style>html,body{margin:0;height:100%;background:#1c1c1c}iframe{border:0;width:100%;height:100%}</style></head>'
      '<body><iframe src="${widget.url}" allow="accelerometer; encrypted-media; gyroscope; picture-in-picture; fullscreen" allowfullscreen referrerpolicy="strict-origin-when-cross-origin"></iframe></body></html>',
      baseUrl: 'https://www.youtube-nocookie.com',
    );

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

// ---------------------------------------------------------------------------
// LeaderboardFreshnessNote
// ---------------------------------------------------------------------------

/// When a board's ranks were worked out, and when they next change - from
/// `meta.updated_at` / `meta.next_update_at` on `GET /leaderboards`.
class LeaderboardFreshness {
  const LeaderboardFreshness({this.updatedAt, this.nextUpdateAt});

  /// Null: not built yet, or a backend that sends no times.
  final DateTime? updatedAt;

  /// Null: due now.
  final DateTime? nextUpdateAt;
}

/// "5 minutes", "1 hour", "2 days" - whole units, rounded down.
String _span(Duration d) {
  final minutes = d.inMinutes;
  if (minutes < 60) return '$minutes minute${minutes == 1 ? '' : 's'}';
  final hours = d.inHours;
  if (hours < 24) return '$hours hour${hours == 1 ? '' : 's'}';
  final days = d.inDays;
  return '$days day${days == 1 ? '' : 's'}';
}

/// "Updated 5 minutes ago · next update in 5 minutes", or the schedule in words
/// when the API sent no time. Worked out on the device clock: a phone that is
/// a few minutes out shows a slightly wrong "ago", never a time in the future -
/// that reads as "just now".
String leaderboardFreshnessText(String period, LeaderboardFreshness freshness, DateTime now) {
  final updatedAt = freshness.updatedAt;
  if (updatedAt == null) {
    return period == RankPeriod.daily
        ? 'Today’s ranks are worked out every few minutes, so there is a short delay after you answer.'
        : 'Ranks on this board are worked out in batches, so your latest answers appear after the next update.';
  }

  final ago = now.difference(updatedAt);
  final updated = ago < const Duration(minutes: 1) ? 'Updated just now' : 'Updated ${_span(ago)} ago';

  final nextAt = freshness.nextUpdateAt;
  final left = nextAt?.difference(now);
  final next = left == null || left < const Duration(minutes: 1)
      ? 'next update in a minute'
      : 'next update in ${_span(left)}';

  return '$updated · $next';
}

/// "When was this worked out?" - the question every leaderboard provokes the
/// moment a child answers and their place does not move. Ranks are rebuilt in
/// batches on intervals an admin sets, so the times come from the API, never a
/// schedule guessed here. Ticks every 30 seconds so "ago" keeps moving.
class LeaderboardFreshnessNote extends StatefulWidget {
  const LeaderboardFreshnessNote({
    super.key,
    required this.period,
    this.freshness = const LeaderboardFreshness(),
  });

  final String period;
  final LeaderboardFreshness freshness;

  @override
  State<LeaderboardFreshnessNote> createState() => _LeaderboardFreshnessNoteState();
}

class _LeaderboardFreshnessNoteState extends State<LeaderboardFreshnessNote> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = leaderboardFreshnessText(widget.period, widget.freshness, DateTime.now());

    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Emoji('🕐', size: 12),
          const SizedBox(width: 6),
          Expanded(child: Text(note, style: AppText.body(size: 12, color: AppColors.ink500))),
        ],
      ),
    );
  }
}
