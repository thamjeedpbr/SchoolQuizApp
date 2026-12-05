import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/features.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';
import 'common.dart';

/// The subjects, as cards pushed sideways with a thumb
/// (`DashboardSubjectRow.vue`). Each goes straight into the feed for that
/// subject. Named subjects only - Random Quiz is the "all subjects" card.
///
/// One lock for the whole row: subject practice is one feature.
class DashboardSubjectRow extends StatelessWidget {
  const DashboardSubjectRow({super.key, required this.subjects, this.loading = false});

  final List<Subject> subjects;
  final bool loading;

  /// Cycled by position so two neighbours never share a colour.
  static const _palette = [
    AppColors.brand500,
    AppColors.accent400,
    AppColors.info500,
    AppColors.pink500,
    AppColors.teal500,
    AppColors.brand600,
  ];

  /// Long names get smaller type rather than a smaller card.
  static double _nameSize(String name) {
    if (name.length > 18) return 11.2;
    if (name.length > 12) return AppText.xs;
    return AppText.sm;
  }

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final locked = !features.has(Feature.subjectPractice);
    final pad = pageSidePad(context);

    final cards = <Widget>[
      if (loading)
        for (var i = 0; i < 5; i++) const SizedBox(width: 112, child: UiSkeleton(height: 112, radius: AppRadii.card))
      else
        for (var i = 0; i < subjects.length; i++)
          _SubjectCard(
            subject: subjects[i],
            tone: _palette[i % _palette.length],
            locked: locked,
            nameSize: _nameSize(subjects[i].name),
            to: features.linkFor(Feature.subjectPractice, '/app/play?subject_id=${subjects[i].id}'),
          ),
    ];

    if (cards.isEmpty) return const SizedBox.shrink();

    return FullBleed(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                cards[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.tone,
    required this.locked,
    required this.nameSize,
    required this.to,
  });

  final Subject subject;
  final Color tone;
  final bool locked;
  final double nameSize;
  final String to;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: locked ? '${subject.name} - locked. Choose a plan to unlock it.' : subject.name,
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openPath(context, to),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Container(
              width: 112,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadii.cardBorder,
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  SubjectMark(subject: subject, size: 48, radius: 24, toneBg: tone),
                  const SizedBox(height: 6),
                  Text(
                    subject.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(size: nameSize, color: AppColors.ink900, height: 1.2),
                  ),
                  const Spacer(),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                    decoration: BoxDecoration(
                      color: locked ? AppColors.pink500 : tone,
                      borderRadius: AppRadii.pillBorder,
                    ),
                    child: Text(
                      locked ? 'Unlock' : 'Start',
                      style: AppText.body(size: AppText.xs2, weight: FontWeight.w700, color: AppColors.white, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            if (locked) const Positioned(top: 6, right: 6, child: UiLockBadge(small: true)),
          ],
        ),
      ),
    );
  }
}
