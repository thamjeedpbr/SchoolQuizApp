// One help desk conversation, as a chat: the child's messages on the right in
// brand purple, the help desk's on the left in white. Opening it marks the
// replies read. A closed conversation is read-only and offers a new one.

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/support/support_widgets.dart';
import '../../widgets/ui/ui.dart';

class SupportThreadScreen extends StatefulWidget {
  const SupportThreadScreen({super.key, required this.id});

  final int id;

  @override
  State<SupportThreadScreen> createState() => _SupportThreadScreenState();
}

class _SupportThreadScreenState extends State<SupportThreadScreen> {
  late final ApiClient _api = context.read<ApiClient>();
  final _message = TextEditingController();
  final _scroll = ScrollController();

  SupportTicket? _ticket;
  bool _loading = true;
  String? _error;

  final List<PickedShot> _shots = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await _api.get('support/tickets/${widget.id}');
      if (!mounted) return;
      setState(() => _ticket = SupportTicket.fromJson(asMap(data) ?? const {}));
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'NOT_FOUND' || e.status == 404
            ? 'This conversation belongs to another student. Switch student to read it.'
            : e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _canSend => !_sending && (_message.text.trim().isNotEmpty || _shots.isNotEmpty);

  Future<void> _send() async {
    if (!_canSend) return;
    setState(() => _sending = true);

    try {
      final data = await _api.multipart(
        'support/tickets/${widget.id}/messages',
        fields: {if (_message.text.trim().isNotEmpty) 'message': _message.text.trim()},
        files: [for (final s in _shots) s.toUpload()],
      );
      if (!mounted) return;
      setState(() {
        _ticket = SupportTicket.fromJson(asMap(data) ?? const {});
        _message.clear();
        _shots.clear();
      });
      FocusScope.of(context).unfocus();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'SUPPORT_TICKET_CLOSED') {
        // Closed while it was open on screen: show it as closed.
        await _load();
      } else {
        final field = e.fieldError('message') ??
            e.errors.entries.where((x) => x.key.startsWith('attachments')).map((x) => x.value.first).firstOrNull;
        if (mounted) toast(context, field ?? e.message);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;

    return Scaffold(
      backgroundColor: AppColors.page,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                _Header(ticket: ticket),
                Expanded(child: _body(ticket)),
                if (ticket != null) ticket.canReply ? _composer(context) : _closed(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(SupportTicket? ticket) {
    if (_loading) return const Center(child: UiSpinner());

    if (_error != null || ticket == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [UiAlert(_error ?? 'We could not open this conversation.', tone: UiAlertTone.error)],
      );
    }

    final messages = ticket.messages ?? const <SupportMessage>[];

    // Reversed, so the newest message sits at the bottom and the list opens
    // there without a scroll jump.
    return RefreshIndicator(
      color: AppColors.brand600,
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        itemCount: messages.length + 1,
        itemBuilder: (context, i) {
          // The oldest item, drawn last, is the note at the top of the thread.
          if (i == messages.length) return _intro(ticket);
          final m = messages[messages.length - 1 - i];
          return Padding(padding: const EdgeInsets.only(bottom: 10), child: _Bubble(message: m));
        },
      ),
    );
  }

  Widget _intro(SupportTicket ticket) {
    final started = DateTime.tryParse(ticket.createdAt)?.toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          if (ticket.questionId != null)
            UiChip('About question #${ticket.questionId}${ticket.subject != null ? ' · ${ticket.subject}' : ''}',
                tone: UiTone.outline),
          if (started != null) ...[
            const SizedBox(height: 8),
            Text(
              'Started ${DateFormat('d MMM yyyy').format(started)}',
              style: AppText.body(size: AppText.sm, color: AppColors.ink400),
            ),
          ],
        ],
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: AppShadows.card,
      ),
      padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + mq.padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_shots.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10, top: 4),
              child: PendingShots(shots: _shots, onRemove: (i) => setState(() => _shots.removeAt(i))),
            ),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AddPictureButton(
                compact: true,
                room: SupportLimits.maxAttachments - _shots.length,
                onPicked: (s) => setState(() => _shots.addAll(s)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _message,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: SupportLimits.messageMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  style: AppText.body(size: 16, color: AppColors.ink900),
                  decoration: uiInputDecoration(placeholder: 'Write a message').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Send',
                child: Pressable(
                  onTap: _send,
                  enabled: _canSend,
                  child: AnimatedContainer(
                    duration: Motion.of(context, Motion.fast),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _canSend ? AppColors.pink500 : AppColors.pink200,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: _sending
                        ? const UiSpinner(size: 18, color: AppColors.white)
                        : const Icon(Icons.send_rounded, size: 20, color: AppColors.white),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _closed(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Container(
      color: AppColors.white,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + mq.padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This conversation is closed.',
            textAlign: TextAlign.center,
            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink500),
          ),
          const SizedBox(height: 10),
          UiButton(
            label: 'Start a new conversation',
            block: true,
            onPressed: () => context.pushReplacement('/app/help/new'),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.ticket});

  final SupportTicket? ticket;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          const AppBackButton(fallback: '/app/help'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t == null ? 'Help desk' : SupportCategory.label(t.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(size: 18, weight: FontWeight.w800),
                ),
                Text('Hywill help desk', style: AppText.body(size: 12, color: AppColors.ink500)),
              ],
            ),
          ),
          if (t != null) SupportStatusChip(t),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final SupportMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine;
    final text = message.message;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Text('Help desk', style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.brand700)),
              ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: mine ? AppColors.brand600 : AppColors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
                boxShadow: mine ? null : AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.attachments.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final a in message.attachments) SupportAttachmentThumb(attachment: a)],
                    ),
                  if (message.attachments.isNotEmpty && (text?.isNotEmpty ?? false)) const SizedBox(height: 8),
                  if (text != null && text.isNotEmpty)
                    SelectableText(
                      text,
                      style: AppText.body(size: 15, color: mine ? AppColors.white : AppColors.ink800, height: 1.45),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
              child: Text(supportWhen(message.createdAt), style: AppText.body(size: AppText.xs, color: AppColors.ink400)),
            ),
          ],
        ),
      ),
    );
  }
}
