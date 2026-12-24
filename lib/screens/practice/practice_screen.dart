import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/catalog.dart';
import '../../services/features.dart';
import '../../services/play_modes.dart';
import '../../theme/tokens.dart';
import '../../widgets/app/app_shell.dart';
import '../../widgets/dashboard/common.dart';
import '../../widgets/shared.dart';
import '../../widgets/ui/ui.dart';

/// Build a practice run: a subject, a way of being asked, start
/// (`pages/app/practice.vue`).
///
/// Both choices feed the one bar at the bottom, which reads them back -
/// "Start Maths · True or False" - so a choice made after scrolling is never
/// silently ignored. Null on both means "a mix", which most children want.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  List<Subject> _subjects = const [];
  bool _loading = true;
  bool _failed = false;

  int? _subjectId;
  String? _type;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final catalog = context.read<Catalog>();
    try {
      final subjects = await catalog.subjects();
      if (mounted) {
        setState(() {
          _subjects = subjects;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();

    // The same features the server will ask for; any one missing turns the
    // button into the way to the plans page.
    final lockedFeature = features.firstLocked(Features.forFeed(type: _type, subjectId: _subjectId));

    String startPath;
    if (lockedFeature != null) {
      startPath = Features.unlockPath(lockedFeature);
    } else {
      final query = <String, String>{
        if (_subjectId != null) 'subject_id': '$_subjectId',
        'type': ?_type,
      };
      startPath = query.isEmpty ? '/app/play' : Uri(path: '/app/play', queryParameters: query).toString();
    }

    final subjectName = _subjects.where((s) => s.id == _subjectId).firstOrNull?.name;
    final typeTitle = QuizTypes.byType(_type)?.title;
    final parts = [?subjectName, ?typeTitle];
    final startLabel = lockedFeature != null
        ? (parts.isNotEmpty ? 'Unlock ${parts.join(' · ')}' : 'Unlock a mix of everything')
        : (parts.isNotEmpty ? 'Start ${parts.join(' · ')}' : 'Start a mix of everything');

    final bottom = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        AppPage(
          onRefresh: _load,
          children: [
            const AppPageHeader(
              back: true,
              emoji: '🎯',
              title: 'Practice',
              subtitle: 'Choose a subject and how you would like to be asked — or start a mix.',
            ),
            if (_failed) ...[
              const UiAlert(
                'We could not load your subjects. You can still start a mixed practice.',
                tone: UiAlertTone.warning,
              ),
              const SizedBox(height: 20),
            ],
            const _Heading('Subject'),
            if (_loading)
              EqualGrid(
                columns: 2,
                gap: 12,
                children: [for (var i = 0; i < 6; i++) const UiSkeleton(height: 64, radius: AppRadii.card)],
              )
            else
              EqualGrid(
                columns: 2,
                gap: 12,
                children: [
                  _Choice(
                    selected: _subjectId == null,
                    label: 'All subjects',
                    onTap: () => setState(() => _subjectId = null),
                    leading: const UiIcon('any-mix', size: 40, fallback: Emoji('🌈', size: 24)),
                  ),
                  for (final subject in _subjects)
                    _Choice(
                      selected: _subjectId == subject.id,
                      label: subject.name,
                      onTap: () => setState(() => _subjectId = subject.id),
                      leading: SubjectMark(subject: subject, size: 40, radius: 12),
                    ),
                ],
              ),
            const SizedBox(height: 32),
            const _Heading('How would you like to be asked?'),
            EqualGrid(
              columns: 2,
              gap: 12,
              children: [
                _Choice(
                  centered: true,
                  small: true,
                  selected: _type == null,
                  label: 'Any way',
                  onTap: () => setState(() => _type = null),
                  leading: const UiIcon('random-quiz', size: 40, fallback: Emoji('🎲', size: 24)),
                ),
                for (final meta in QuizTypes.all)
                  _Choice(
                    centered: true,
                    small: true,
                    selected: _type == meta.type,
                    label: meta.title,
                    onTap: () => setState(() => _type = meta.type),
                    leading: UiIcon(meta.icon, size: 40, fallback: Emoji(meta.emoji, size: 24)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Whichever you pick, the app still chooses the next question for you — by your class, '
              'your language and how you have been doing.',
              style: AppText.body(size: AppText.sm, color: AppColors.ink500),
            ),
            // Clears the sticky bar, so the last row is never under it.
            const SizedBox(height: 80),
          ],
        ),

        // Sticky above the floating bottom nav, inside the content column.
        Positioned(
          left: pageSidePad(context),
          right: pageSidePad(context),
          bottom: bottom + 12,
          child: UiButton(
            label: startLabel,
            size: UiButtonSize.lg,
            block: true,
            onPressed: () => openPath(context, startPath),
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: AppText.body(size: AppText.sm, weight: FontWeight.w800, color: AppColors.ink400)
              .copyWith(letterSpacing: 0.35),
        ),
      ),
    );
  }
}

/// One choice tile - a toggle, not a link (`aria-pressed`).
class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.label,
    required this.onTap,
    required this.leading,
    this.centered = false,
    this.small = false,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget leading;
  final bool centered;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        // `transition-colors`: Tailwind's default 150ms curve.
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          curve: Motion.standard,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            // Pink is the guide's colour for "this one is on", as on Timed.
            color: selected ? AppColors.pink50 : AppColors.white,
            borderRadius: AppRadii.cardBorder,
            border: Border.all(color: selected ? AppColors.pink500 : Colors.transparent, width: 2),
            boxShadow: selected ? null : AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: centered ? TextAlign.center : TextAlign.start,
                style: AppText.body(
                  size: small ? AppText.sm : AppText.base,
                  weight: FontWeight.w700,
                  color: AppColors.ink800,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
