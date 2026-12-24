// Starting a help desk conversation: what it is about, the message, and any
// screenshots. Opened from the help desk, or from a question's answer with the
// question already attached (`?question_id=&subject_id=&category=`).

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/support/support_widgets.dart';
import '../../widgets/ui/ui.dart';

class SupportNewScreen extends StatefulWidget {
  const SupportNewScreen({super.key, this.query = const {}});

  final Map<String, String> query;

  @override
  State<SupportNewScreen> createState() => _SupportNewScreenState();
}

class _SupportNewScreenState extends State<SupportNewScreen> {
  late final ApiClient _api = context.read<ApiClient>();
  final _message = TextEditingController();

  late String? _category = SupportCategory.all.contains(widget.query['category']) ? widget.query['category'] : null;
  late final int? _questionId = int.tryParse(widget.query['question_id'] ?? '');
  late final int? _subjectId = int.tryParse(widget.query['subject_id'] ?? '');

  final List<PickedShot> _shots = [];
  bool _sending = false;
  ApiError? _error;
  bool _tried = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  bool get _hasContent => _message.text.trim().isNotEmpty || _shots.isNotEmpty;

  Future<void> _send() async {
    setState(() {
      _tried = true;
      _error = null;
    });
    if (_category == null || !_hasContent) return;

    setState(() => _sending = true);
    try {
      final data = await _api.multipart(
        'support/tickets',
        fields: {
          'category': _category!,
          if (_message.text.trim().isNotEmpty) 'message': _message.text.trim(),
          if (_questionId != null) 'question_id': '$_questionId',
          if (_subjectId != null) 'subject_id': '$_subjectId',
        },
        files: [for (final s in _shots) s.toUpload()],
      );
      final ticket = SupportTicket.fromJson(asMap(data) ?? const {});
      if (!mounted) return;
      toast(context, 'Sent. We will reply here.');
      // Straight into the conversation; back returns to wherever they started.
      context.pushReplacement('/app/help/${ticket.id}');
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final messageError = _error?.fieldError('message') ??
        _error?.fieldError('attachments') ??
        (_tried && !_hasContent ? 'Write a message or add a picture.' : null);
    final attachmentError = _error?.errors.entries
        .where((e) => e.key.startsWith('attachments.'))
        .map((e) => e.value.first)
        .firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.page,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + mq.padding.bottom + mq.viewInsets.bottom),
              children: [
                const AppHeroHeader(title: 'Write to us', subtitle: 'A person reads every message.', back: true),
                const SizedBox(height: 20),

                if (_questionId != null) ...[
                  const UiAlert(
                    'We will attach the question you were answering, so you do not need to copy it.',
                    tone: UiAlertTone.info,
                  ),
                  const SizedBox(height: 16),
                ],

                Text('What is it about?', style: AppText.display(size: 18, weight: FontWeight.w700)),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    for (final c in SupportCategory.all)
                      _CategoryCard(
                        category: c,
                        selected: _category == c,
                        onTap: () => setState(() => _category = c),
                      ),
                  ],
                ),
                if (_tried && _category == null) ...[
                  const SizedBox(height: 6),
                  Text('Choose one.', style: AppText.body(size: AppText.sm, color: AppColors.wrong600)),
                ],
                const SizedBox(height: 20),

                UiField(
                  label: 'Your message',
                  error: messageError,
                  child: TextField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: SupportLimits.messageMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    style: AppText.body(size: 16, color: AppColors.ink900),
                    decoration: uiInputDecoration(
                      placeholder: _category == SupportCategory.questionError
                          ? 'What is wrong with the question?'
                          : 'Tell us what happened',
                      invalid: messageError != null,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                PendingShots(shots: _shots, onRemove: (i) => setState(() => _shots.removeAt(i))),
                if (_shots.isNotEmpty) const SizedBox(height: 12),
                Row(
                  children: [
                    AddPictureButton(
                      room: SupportLimits.maxAttachments - _shots.length,
                      onPicked: (s) => setState(() => _shots.addAll(s)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Up to ${SupportLimits.maxAttachments} pictures',
                        style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                      ),
                    ),
                  ],
                ),
                if (attachmentError != null) ...[
                  const SizedBox(height: 6),
                  Text(attachmentError, style: AppText.body(size: AppText.sm, color: AppColors.wrong600)),
                ],

                if (_error != null && _error!.errors.isEmpty) ...[
                  const SizedBox(height: 16),
                  UiAlert(_error!.message, tone: UiAlertTone.error),
                ],

                const SizedBox(height: 24),
                UiButton(label: 'Send', size: UiButtonSize.lg, block: true, loading: _sending, onPressed: _send),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.selected, required this.onTap});

  final String category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: SupportCategory.label(category),
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.brand50 : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.brand600 : AppColors.ink200, width: selected ? 2 : 1),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Emoji(SupportCategory.emoji(category), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  SupportCategory.label(category),
                  maxLines: 2,
                  style: AppText.body(
                    size: 14,
                    weight: FontWeight.w700,
                    color: selected ? AppColors.brand700 : AppColors.ink800,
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
