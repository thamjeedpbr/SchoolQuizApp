import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' hide Banner;
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../models/topper.dart';
import '../../services/features.dart';
import '../../services/play_closed.dart';
import '../../services/push_service.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/app/push_card.dart';
import '../../widgets/app/welcome_guide.dart';
import '../../widgets/app_header/app_header.dart';
import '../../widgets/dashboard/action_grid.dart';
import '../../widgets/dashboard/banners.dart';
import '../../widgets/dashboard/common.dart';
import '../../widgets/dashboard/daily_card.dart';
import '../../widgets/dashboard/start_grid.dart';
import '../../widgets/dashboard/stats_row.dart';
import '../../widgets/dashboard/topper_certificate.dart';
import '../../widgets/ui/ui.dart';

/// The home screen: who you are, where you are, and the ways out
/// (`pages/app/index.vue`).
///
/// Greeting, the four numbers, whatever is being promoted, three ways to
/// start, the quick links. Every block loads and fails on its own - a slow
/// leaderboard must not hold up the greeting, and a failed stats call must not
/// stop a child answering.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.openCertificate = false});

  /// "Get certificate" in our WhatsApp chat, or a notification, lands here with `?certificate=1`.
  final bool openCertificate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ProgressSummary? _progress;
  int _unread = 0;
  int? _rank;
  List<Banner> _banners = const [];

  /// The one certificate the home screen offers - the API sends best first.
  TopperTitle? _bestTitle;
  bool _loadingProgress = true;
  final _daily = GlobalKey<DailyStatusState>();

  ApiClient get _api => context.read<ApiClient>();
  late final ValueNotifier<int> _received = context.read<PushService>().received;

  @override
  void initState() {
    super.initState();
    _loadAll();
    // The bell lights up while the screen is open, not only on the next visit.
    _received.addListener(_loadUnread);
    playClosed.addListener(_afterPlaying);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeShowWelcomeGuide(context).ignore();
    });
  }

  @override
  void dispose() {
    _received.removeListener(_loadUnread);
    playClosed.removeListener(_afterPlaying);
    super.dispose();
  }

  /// The points, rank and certificate have moved; banners have not.
  void _afterPlaying() {
    _loadProgress();
    _loadUnread();
    _loadRank();
    _loadTopRanks();
  }

  /// Fired together, settled independently.
  Future<void> _loadAll() =>
      Future.wait([_loadProgress(), _loadUnread(), _loadRank(), _loadBanners(), _loadTopRanks()]);

  /// A notification tapped with this screen already open changes only the address.
  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (widget.openCertificate && !old.openCertificate) _loadTopRanks();
  }

  /// The boards this child is in the top ten of right now. Only the BEST one
  /// is celebrated, in the greeting itself; a certificate for each other place
  /// is on the leaderboard. Behind the plan's leaderboards feature, like every other rank in the app; a
  /// child without it, or with no titles, sees the greeting as it always was.
  Future<void> _loadTopRanks() async {
    var titles = const <TopperTitle>[];
    if (context.read<Features>().has(Feature.leaderboards)) {
      try {
        titles = asList(asMap(await _api.get('me/top-ranks'))?['titles'], TopperTitle.fromJson);
      } catch (_) {
        titles = const [];
      }
    }
    if (!mounted) return;
    final best = titles.firstOrNull;
    setState(() => _bestTitle = best);

    // Straight away, once: a pull to refresh should not pop it up again.
    if (!widget.openCertificate) return;
    context.go('/app');
    if (best == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openCertificate(context.read<AuthStore>().student, best);
    });
  }

  void _openCertificate(Student? student, TopperTitle title) => showTopperCertificate(
    context,
    name: student?.name ?? '',
    titles: [title],
    school: student?.school?.nameEn ?? student?.schoolNameOther,
    gender: student?.gender,
    exam: student?.examCategory?.code,
  );

  /// Anonymous: a banner is the same for every child, and the endpoint is
  /// public. An empty list is the normal answer.
  Future<void> _loadBanners() async {
    List<Banner> banners;
    try {
      banners = asList(await _api.get('banners', anonymous: true), Banner.fromJson);
    } catch (_) {
      banners = const [];
    }
    if (mounted) setState(() => _banners = banners);
  }

  /// One headline rank: `scope=overall` asks for one board, and all-time
  /// rather than weekly so a child who has a rank is not shown "—" on Monday.
  Future<void> _loadRank() async {
    // Asked only when the plan has it: a lapsed family's home screen would
    // otherwise fire a refused request (and an account re-read) every visit.
    if (!context.read<Features>().has(Feature.leaderboards)) {
      if (mounted) setState(() => _rank = null);
      return;
    }
    int? rank;
    try {
      final data = asMap(await _api.get('me/rank', query: {'period': 'all_time', 'scope': 'overall'}));
      rank = data == null ? null : MyRanks.fromJson(data).ranks['overall']?.rank;
    } catch (_) {
      rank = null;
    }
    if (mounted) setState(() => _rank = rank);
  }

  /// `subjects=0` drops the per-subject breakdown the card never reads.
  Future<void> _loadProgress() async {
    if (!context.read<Features>().has(Feature.progressStats)) {
      if (mounted) {
        setState(() {
          _progress = null;
          _loadingProgress = false;
        });
      }
      return;
    }
    ProgressSummary? progress;
    try {
      final data = asMap(await _api.get('me/progress', query: {'subjects': 0}));
      progress = data == null ? null : ProgressSummary.fromJson(data);
    } catch (_) {
      progress = null;
    }
    if (mounted) {
      setState(() {
        _progress = progress;
        _loadingProgress = false;
      });
    }
  }

  Future<void> _loadUnread() async {
    var unread = 0;
    try {
      unread = asInt(asMap(await _api.get('notifications/unread-count'))?['unread_count']);
    } catch (_) {
      unread = 0;
    }
    if (mounted) setState(() => _unread = unread);
  }

  @override
  Widget build(BuildContext context) {
    final student = context.watch<AuthStore>().student;
    final progress = _progress;
    final best = _bestTitle;

    Widget stats;
    if (_loadingProgress) {
      stats = const UiSkeleton(height: 104, radius: AppRadii.card);
    } else if (progress != null) {
      stats = DashboardStatsRow(
        level: progress.level.number,
        points: progress.pointsTotal,
        accuracy: progress.accuracy,
        answered: progress.answered,
        rank: _rank,
      );
    } else {
      stats = UiLoadFailed(
        'We could not load your progress just now. You can still answer questions.',
        tone: UiAlertTone.warning,
        onRetry: () {
          setState(() => _loadingProgress = true);
          _loadProgress();
        },
      );
    }

    // Tight on purpose (`gap-3`): the four blocks read as one panel stack.
    final blocks = <Widget>[
      stats,
      if (_banners.isNotEmpty) DashboardBanners(banners: _banners),
      // Open to every child, paid or not, once a day - so it comes first.
      DashboardDailyCard(statusKey: _daily),
      const DashboardStartGrid(),
      DashboardActionGrid(unread: _unread),
    ];

    return AppPage(
      padTop: false,
      onRefresh: () => Future.wait([_loadAll(), ?_daily.currentState?.reload()]),
      children: [
        FullBleed(
          child: AppHeader(
            name: student?.name ?? 'there',
            subtitle: 'Keep learning, keep growing!',
            gender: student?.gender,
            unread: _unread,
            title: best,
            onCertificate: best == null ? null : () => _openCertificate(student, best),
          ),
        ),
        // The page's one entrance: its blocks slide up, a beat apart. No fade
        // of their own - the tab's fade covers it, and a move alone is free.
        // Keyed by place, so a skeleton swapping for content does not replay.
        for (final (i, block) in blocks.indexed) ...[
          const SizedBox(height: 12),
          Entrance(
            key: ValueKey(i),
            style: EntranceStyle.rise,
            delay: Motion.stagger * i,
            builder: (k, child) => Transform.translate(offset: Offset(0, 14 * (1 - k)), child: child),
            child: block,
          ),
        ],
        // Last, under the fold: an invitation, never in the way of practising.
        const PushCard(margin: EdgeInsets.only(top: 12)),
      ],
    );
  }
}
