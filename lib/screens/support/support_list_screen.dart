// The help desk: the acting child's conversations with an administrator,
// newest activity first. Not a plan feature - a lapsed family can still report
// a wrong question. Backend: docs/help-desk.md.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../router.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/shared.dart';
import '../../widgets/support/support_widgets.dart';
import '../../widgets/ui/ui.dart';

class SupportListScreen extends StatefulWidget {
  const SupportListScreen({super.key});

  @override
  State<SupportListScreen> createState() => _SupportListScreenState();
}

class _SupportListScreenState extends State<SupportListScreen> {
  late final ApiClient _api = context.read<ApiClient>();

  final List<SupportTicket> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  int _lastPage = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final res = await _api.list('support/tickets', SupportTicket.fromJson, query: {'page': 1});
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.items);
        _page = 1;
        _lastPage = res.meta.lastPage;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, 'We could not load your messages.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _more() async {
    if (_loadingMore || _page >= _lastPage) return;
    setState(() => _loadingMore = true);
    try {
      final res = await _api.list('support/tickets', SupportTicket.fromJson, query: {'page': _page + 1});
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _page = res.meta.currentPage;
        _lastPage = res.meta.lastPage;
      });
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(String path) async {
    await openPathAwait(context, path);
    // A reply read, or a new conversation started: the list has moved on.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: _load,
      children: [
        const SizedBox(height: 16),
        const AppHeroHeader(title: 'Help desk', subtitle: 'Ask us anything. We reply here.', back: true),
        const SizedBox(height: 16),
        // With nothing to list, the button is inside the empty card instead.
        if (_loading || _error != null || _items.isNotEmpty) ...[
          UiButton(
            label: 'Write to us',
            block: true,
            onPressed: () => _open('/app/help/new'),
          ),
          const SizedBox(height: 20),
        ],
        if (_loading)
          for (var i = 0; i < 3; i++) ...[
            const UiSkeleton(height: 84, radius: 20),
            const SizedBox(height: 12),
          ]
        else if (_error != null)
          UiAlert(_error!, tone: UiAlertTone.error)
        else if (_items.isEmpty)
          UiCard(
            child: UiEmptyState(
              emoji: '💬',
              title: 'No messages yet',
              description: 'Found a mistake in a question, or stuck on one? Tell us and we will reply here.',
              child: UiButton(label: 'Write to us', onPressed: () => _open('/app/help/new')),
            ),
          )
        else ...[
          for (final t in _items) ...[
            _TicketRow(ticket: t, onTap: () => _open('/app/help/${t.id}')),
            const SizedBox(height: 12),
          ],
          if (_page < _lastPage)
            UiButton(
              label: 'Show older',
              variant: UiButtonVariant.ghost,
              loading: _loadingMore,
              onPressed: _more,
            ),
        ],
      ],
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.ticket, required this.onTap});

  final SupportTicket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final about = [
      SupportCategory.label(ticket.category),
      if (ticket.subject != null) ticket.subject!,
    ].join(' · ');

    return Semantics(
      button: true,
      label: '$about. ${ticket.hasUnreadReply ? 'New reply. ' : ''}${ticket.lastMessage ?? ''}',
      excludeSemantics: true,
      child: UiCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Emoji(SupportCategory.emoji(ticket.category), size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          about,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.display(size: 16, weight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        supportWhen(ticket.lastMessageAt ?? ticket.createdAt),
                        style: AppText.body(size: AppText.sm, color: AppColors.ink400),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (ticket.lastMessage?.isNotEmpty ?? false) ? ticket.lastMessage! : '📷 Picture',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      size: 14,
                      weight: ticket.hasUnreadReply ? FontWeight.w700 : FontWeight.w500,
                      color: ticket.hasUnreadReply ? AppColors.ink900 : AppColors.ink500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SupportStatusChip(ticket),
                      if (ticket.hasUnreadReply) ...[
                        const SizedBox(width: 8),
                        const UiChip('New reply', tone: UiTone.brand),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
