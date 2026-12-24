// `pages/app/timed.vue` - choose what the minute is about, then start.
//
// The lists come from `GET feed/timed-options`: the subjects and exams an
// administrator ticked for Timed Quiz, and only choices with a question behind
// them. Everything starts on "All", so Start works with no choosing, and a
// failed list simply leaves the filters out. Question type is not a choice:
// the minute mixes every type at random.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/features.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/shared.dart';
import '../../widgets/ui/ui.dart';

class TimedScreen extends StatefulWidget {
  const TimedScreen({super.key});

  @override
  State<TimedScreen> createState() => _TimedScreenState();
}

class _TimedScreenState extends State<TimedScreen> {
  TimedOptions? _options;
  bool _loading = true;
  bool _failed = false;

  int? _subjectId;
  int? _examCategoryId;
  String? _difficulty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_failed) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final data = await context.read<ApiClient>().get('feed/timed-options');
      if (mounted) setState(() => _options = TimedOptions.fromJson(asMap(data) ?? const {}));
    } on ApiError catch (e) {
      final feature = e.feature;
      if (mounted && e.code == 'FEATURE_LOCKED' && feature != null) {
        context.go(Features.unlockPath(feature));
      } else if (mounted) {
        setState(() => _failed = _options == null);
      }
    } catch (_) {
      // The quiz still starts without the filters; the page says so.
      if (mounted) setState(() => _failed = _options == null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _startPath => Uri(path: '/app/play', queryParameters: {
        'timed': '1',
        if (_subjectId != null) 'subject_id': '$_subjectId',
        if (_examCategoryId != null) 'exam_category_id': '$_examCategoryId',
        'difficulty': ?_difficulty,
      }).toString();

  @override
  Widget build(BuildContext context) {
    final o = _options;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        AppPage(
          onRefresh: _load,
          children: [
            const SizedBox(height: 16),
            const AppHeroHeader(title: 'Timed Quiz', subtitle: '5 questions in 1 minute. Choose and go!', back: true),
            const SizedBox(height: 24),
            if (_loading) ...[
              const UiSkeleton(height: 176, radius: AppRadii.card),
              const SizedBox(height: 16),
              const UiSkeleton(height: 96, radius: AppRadii.card),
            ] else if (_failed)
              UiLoadFailed(
                'We could not load the choices. You can still start a mixed quiz, or try again.',
                tone: UiAlertTone.warning,
                onRetry: _load,
              )
            else if (o != null) ...[
              if (o.subjects.isNotEmpty) ...[
                _heading('Subject'),
                _subjects(o.subjects),
                const SizedBox(height: 24),
              ],
              ..._group<int>(
                'Exam',
                'All exams',
                [for (final c in o.examCategories) UiOption(c.id, c.shortName ?? c.name)],
                _examCategoryId,
                (v) => _examCategoryId = v,
              ),
              ..._group<String>('How hard?', 'Mixed', [for (final d in o.difficulties) UiOption(d.value, d.label)], _difficulty, (v) => _difficulty = v),
            ],
            // Room for the Start button floating over the end of the list.
            const SizedBox(height: 72),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          // The shell's padding already includes the floating bar.
          bottom: 10 + bottom,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 688),
              child: UiButton(
                label: 'Start the clock ⏱️',
                size: UiButtonSize.lg,
                block: true,
                onPressed: () => context.push(_startPath),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(header: true, child: Text(text, style: AppText.display(size: 18, color: AppColors.ink900))),
      );

  Widget _subjects(List<Subject> subjects) {
    final tiles = <Widget>[
      _SubjectTile(
        label: 'All subjects',
        mark: const UiIcon('random-quiz', size: 48, fallback: Emoji('🎲', size: 36)),
        selected: _subjectId == null,
        onTap: () => setState(() => _subjectId = null),
      ),
      for (final s in subjects)
        _SubjectTile(
          label: s.name,
          mark: SubjectMark(subject: s, size: 48, radius: 12),
          selected: _subjectId == s.id,
          onTap: () => setState(() => _subjectId = s.id),
        ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        // Two on a phone: Malayalam names are single long words that a third
        // of the width cannot hold.
        final columns = c.maxWidth >= 600 ? 4 : 2;
        return Column(
          children: [
            for (var start = 0; start < tiles.length; start += columns) ...[
              if (start > 0) const SizedBox(height: 12),
              // A grid row: every tile in it as tall as the tallest.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < columns; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(child: start + i < tiles.length ? tiles[start + i] : const SizedBox()),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  /// A row of pills. A list of one is no choice, so it is left out.
  List<Widget> _group<T>(String title, String all, List<UiOption<T>> items, T? value, ValueChanged<T?> onPick) {
    if (items.length < 2) return const [];

    return [
      _heading(title),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Pill(label: all, selected: value == null, onTap: () => setState(() => onPick(null))),
          for (final item in items)
            _Pill(
              label: item.label,
              selected: item.value == value,
              onTap: () => setState(() => onPick(item.value)),
            ),
        ],
      ),
      const SizedBox(height: 24),
    ];
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.label, required this.mark, required this.selected, required this.onTap});
  final String label;
  final Widget mark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? AppColors.pink50 : AppColors.white,
            borderRadius: AppRadii.cardBorder,
            border: Border.all(color: selected ? AppColors.pink500 : AppColors.white, width: 2),
            boxShadow: selected ? null : AppShadows.card,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              mark,
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppText.body(size: AppText.sm, weight: FontWeight.w700, color: AppColors.ink900, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.pink500 : AppColors.white,
            borderRadius: AppRadii.pillBorder,
            border: Border.all(color: selected ? AppColors.pink500 : AppColors.ink200, width: 2),
          ),
          child: Text(
            label,
            style: AppText.body(size: 14, weight: FontWeight.w700, color: selected ? AppColors.white : AppColors.ink700),
          ),
        ),
      ),
    );
  }
}
