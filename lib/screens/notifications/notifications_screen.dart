// `pages/app/notifications.vue` - the account's inbox, one list for the whole
// family. Which child each one is about is in its payload; the filter narrows
// the list for a parent who wants one child's.

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/notification_target.dart';
import '../../services/push_service.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/app/push_card.dart';
import '../../widgets/ui/ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final ApiClient _api = context.read<ApiClient>();

  late final ValueNotifier<int> _received = context.read<PushService>().received;

  List<AppNotification> _items = [];
  bool _loading = true;
  bool _failed = false;
  int _filterStudent = 0;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _received.addListener(_loadQuietly);
  }

  @override
  void dispose() {
    _received.removeListener(_loadQuietly);
    super.dispose();
  }

  /// A push landed: the new row slides in without the list blinking away.
  void _loadQuietly() => _load(quiet: true);

  Future<void> _load({bool quiet = false}) async {
    final seq = ++_seq;
    if (!quiet) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final page = await _api.list(
        'notifications',
        AppNotification.fromJson,
        query: {'student_id': _filterStudent == 0 ? null : _filterStudent, 'per_page': 30},
      );
      if (mounted && seq == _seq) {
        setState(() {
          _items = page.items;
          _failed = false;
        });
      }
    } catch (_) {
      // A quiet refresh that fails keeps what is already on screen.
      if (mounted && seq == _seq && !quiet) {
        setState(() {
          _items = [];
          _failed = true;
        });
      }
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  void _replace(String id, bool isRead) {
    setState(() => _items = [for (final i in _items) i.id == id ? i.copyWith(isRead: isRead) : i]);
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.isRead) return;

    // Flipped locally first: the list must not wait on a round trip to feel read.
    _replace(item.id, true);

    try {
      await _api.post('notifications/${item.id}/read');
    } catch (_) {
      if (mounted) _replace(item.id, false);
    }
  }

  /// Reads it and goes where it leads - nowhere, for a message that is only a message.
  void _tap(AppNotification item) {
    _markRead(item).ignore();
    context.read<NotificationOpener>().open(NotificationTarget.fromInbox(item)).ignore();
  }

  Future<void> _markAllRead() async {
    setState(() => _items = [for (final i in _items) i.copyWith(isRead: true)]);

    try {
      await _api.post('notifications/read-all');
    } catch (_) {
      if (mounted) await _load();
    }
  }

  String _when(String iso) {
    final date = DateTime.tryParse(iso);
    return date == null ? '' : DateFormat('d MMM').format(date.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final hasUnread = _items.any((i) => !i.isRead);

    return AppPage(
      onRefresh: _load,
      children: [
        const SizedBox(height: 16),
        const AppHeroHeader(title: 'Notifications', back: true),
        const SizedBox(height: 16),
        const PushCard(margin: EdgeInsets.only(bottom: 16)),

        // "Whose notifications · clear them" belongs with the list it acts on.
        if (auth.hasSeveralChildren || hasUnread) ...[
          Row(
            children: [
              if (auth.hasSeveralChildren)
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: UiSelect<int>(
                      options: [
                        const UiOption(0, 'Everyone'),
                        for (final s in auth.students) UiOption(s.id, s.name),
                      ],
                      value: _filterStudent,
                      icon: '👧',
                      artwork: 'profile',
                      title: 'Whose notifications',
                      onChanged: (v) {
                        setState(() => _filterStudent = v);
                        _load();
                      },
                    ),
                  ),
                  ),
                )
              else
                const Spacer(),
              if (hasUnread) ...[
                const SizedBox(width: 12),
                UiButton(
                  label: 'Mark all read',
                  variant: UiButtonVariant.secondary,
                  size: UiButtonSize.sm,
                  onPressed: _markAllRead,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
        ],

        if (_loading)
          for (var n = 0; n < 4; n++) ...[
            const UiSkeleton(height: 72, radius: AppRadii.card),
            const SizedBox(height: 12),
          ]
        else if (_failed)
          UiLoadFailed('We could not load your notifications. Check your connection and try again.', onRetry: _load)
        else if (_items.isNotEmpty)
          UiCard(
            padded: false,
            child: ClipRRect(
              borderRadius: AppRadii.cardBorder,
              child: Column(
                children: [
                  for (final (i, item) in _items.indexed) ...[
                    if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.ink100),
                    _NotificationRow(item: item, when: _when(item.createdAt), onTap: () => _tap(item)),
                  ],
                ],
              ),
            ),
          )
        else
          UiCard(
            child: UiEmptyState(
              emoji: '📭',
              title: 'Nothing here yet',
              description:
                  'Badges you earn and levels you reach will show up here, so you do not miss them if the app is closed.',
              child: UiButton(label: 'Answer a question', onPressed: () => context.push('/app/play')),
            ),
          ),
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.when, required this.onTap});
  final AppNotification item;
  final String when;
  final VoidCallback onTap;

  /// The picture that says what kind of message this is, before it is read.
  /// Read from where the row leads first, then from its type; a bell otherwise.
  static String _artwork(AppNotification item) {
    final type = item.type;
    return switch (item.destination) {
      'badges' => 'rewards',
      'journey' => 'journey',
      'leaderboards' => 'rank',
      'certificate' => 'certificate',
      'progress' => 'progress',
      'subscription' => 'plan',
      'daily_quiz' => 'daily-quiz',
      'timed_quiz' => 'timed-quiz',
      'photo_quiz' => 'photo-quiz',
      'random_quiz' => 'random-quiz',
      'new_questions' => 'new-questions',
      'smart_revision' => 'smart-revision',
      'question_group' => 'group-quiz',
      'tutorial' => 'tutorial',
      _ when type.contains('badge') => 'rewards',
      _ when type.contains('level') => 'level',
      _ when type.contains('daily') => 'daily-quiz',
      _ when type.contains('announcement') => 'updates',
      _ => 'notification',
    };
  }

  @override
  Widget build(BuildContext context) {
    final meta = [when, if (item.studentName != null) item.studentName!].where((s) => s.isNotEmpty).join(' · ');

    return Material(
      color: item.isRead ? AppColors.white : AppColors.brand50.withValues(alpha: 0.6),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UiIcon(_artwork(item), size: 40, fallback: const Emoji('🔔', size: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.title != null)
                      Text(item.title!, style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink900)),
                    if (item.body != null) Text(item.body!, style: AppText.body(size: 14, color: AppColors.ink600)),
                    const SizedBox(height: 4),
                    Text(meta, style: AppText.body(size: AppText.sm, color: AppColors.ink400)),
                  ],
                ),
              ),
              if (!item.isRead)
                Semantics(
                  label: 'Unread',
                  child: Container(
                    margin: const EdgeInsets.only(top: 8, left: 12),
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(color: AppColors.brand600, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
