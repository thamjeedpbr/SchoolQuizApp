// `pages/app/tutorial.vue` - how to use the app, one topic per feature, in
// Malayalam or English.
//
// The words come from `GET tutorial`, so they can be corrected without a
// release. Both languages arrive together and the switch is instant.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/tutorial/topic_icon.dart';
import '../../widgets/ui/ui.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  static const _storageKey = 'sq.tutorial_lang';

  List<TutorialTopic> _topics = const [];
  bool _loading = true;
  bool _failed = false;

  /// Opens in the language the student studies in; a change is remembered.
  late String _lang = context.read<AuthStore>().student?.mediumPreference == 'en' ? 'en' : 'ml';

  /// One open at a time, so the page stays short on a phone.
  String? _openKey;

  /// Topics that have been opened, on this phone: each gets a tick, so a child
  /// can see which ones are left to read.
  static const _seenKey = 'sq.tutorial_seen';
  Set<String> _seen = const {};

  @override
  void initState() {
    super.initState();
    _restoreLang();
    _restoreSeen();
    _load();
  }

  Future<void> _restoreSeen() async {
    final saved = (await SharedPreferences.getInstance()).getStringList(_seenKey);
    if (mounted && saved != null) setState(() => _seen = {..._seen, ...saved});
  }

  Future<void> _markSeen(String? key) async {
    if (key == null || _seen.contains(key)) return;
    setState(() => _seen = {..._seen, key});
    await (await SharedPreferences.getInstance()).setStringList(_seenKey, _seen.toList());
  }

  Future<void> _restoreLang() async {
    final saved = (await SharedPreferences.getInstance()).getString(_storageKey);
    if (mounted && (saved == 'ml' || saved == 'en')) setState(() => _lang = saved!);
  }

  Future<void> _setLang(String value) async {
    setState(() => _lang = value);
    await (await SharedPreferences.getInstance()).setString(_storageKey, value);
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final api = context.read<ApiClient>();

    try {
      final topics = asList(await api.get('tutorial', anonymous: true), TutorialTopic.fromJson);
      if (!mounted) return;
      setState(() {
        _topics = topics;
        _openKey ??= topics.firstOrNull?.key;
      });
      // The first topic opens by itself, so it has been shown.
      _markSeen(_openKey);
    } catch (_) {
      if (mounted && _topics.isEmpty) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ml = _lang == 'ml';

    return AppPage(
      onRefresh: _load,
      children: [
        const SizedBox(height: 16),
        AppHeroHeader(
          title: ml ? 'എങ്ങനെ ഉപയോഗിക്കാം?' : 'How to use the app',
          back: true,
          subtitle: ml ? 'ഒരു വിഷയം അമർത്തി വായിക്കൂ' : 'Tap a topic to read it',
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.15),
                  borderRadius: AppRadii.pillBorder,
                ),
                child: Row(children: [_langButton('ml', 'മലയാളം'), _langButton('en', 'English')]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (_loading)
          for (var i = 0; i < 6; i++) ...[
            const UiSkeleton(height: 64, radius: AppRadii.card),
            const SizedBox(height: 12),
          ]
        else if (_failed) ...[
          const UiAlert('We could not load the tutorial. Check your connection.', tone: UiAlertTone.error),
          const SizedBox(height: 12),
          Center(child: UiButton(label: 'Try again', variant: UiButtonVariant.secondary, onPressed: _load)),
        ] else
          for (final topic in _topics) ...[
            _TopicCard(
              key: ValueKey(topic.key),
              topic: topic,
              lang: _lang,
              open: _openKey == topic.key,
              seen: _seen.contains(topic.key),
              onTap: () {
                setState(() => _openKey = _openKey == topic.key ? null : topic.key);
                _markSeen(_openKey);
              },
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _langButton(String value, String label) {
    final on = _lang == value;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _setLang(value),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.white : Colors.transparent,
              borderRadius: AppRadii.pillBorder,
            ),
            child: Text(
              label,
              style: AppText.body(size: 14, weight: FontWeight.w800, color: on ? AppColors.brand700 : AppColors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    super.key,
    required this.topic,
    required this.lang,
    required this.open,
    required this.seen,
    required this.onTap,
  });
  final TutorialTopic topic;
  final String lang;
  final bool open;

  /// Opened at least once: a tick beside the title.
  final bool seen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final steps = topic.steps[lang] ?? const <String>[];

    return UiCard(
      padded: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            hint: seen ? 'Read' : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    TutorialTopicIcon(topicKey: topic.key, emoji: topic.emoji),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        topic.title[lang] ?? '',
                        style: AppText.display(size: 16, color: AppColors.ink900, height: 1.35),
                      ),
                    ),
                    if (seen) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AppColors.brand100, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, size: 16, color: AppColors.brand700),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: AppColors.brand600),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
              child: Column(
                children: [
                  for (final (i, step) in steps.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: AppColors.accent400, shape: BoxShape.circle),
                          child: Text('${i + 1}', style: AppText.display(size: 14, color: AppColors.ink900, height: 1)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(step, style: AppText.body(size: 15, color: AppColors.ink700, height: 1.6)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
