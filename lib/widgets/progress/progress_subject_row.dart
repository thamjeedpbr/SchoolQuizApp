import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../router.dart';
import '../../services/features.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// One subject's standing: difficulty band, mastery and accuracy - the port of
/// ProgressSubjectRow.vue.
///
/// The band matters more than it looks: it is what the feed uses to decide how
/// hard the next question is, so showing it explains why the questions changed.
class ProgressSubjectRow extends StatelessWidget {
  const ProgressSubjectRow({super.key, required this.row, this.last = false});
  final SubjectProgress row;

  /// The last row has no rule under it (`last:border-0`).
  final bool last;

  static const _bandTone = {'easy': UiTone.correct, 'medium': UiTone.accent, 'hard': UiTone.wrong};

  @override
  Widget build(BuildContext context) {
    final features = context.watch<Features>();
    final open = features.has(Feature.subjectPractice);
    final band = row.currentDifficulty;
    final bandLabel = band.isEmpty ? band : '${band[0].toUpperCase()}${band.substring(1)}';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.ink100)),
      ),
      child: Row(
        children: [
          SubjectMark(subject: row.subject, size: 40, radius: 12),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        row.subject.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    UiChip(bandLabel, tone: _bandTone[band] ?? UiTone.neutral),
                  ],
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: '${row.subject.name} mastery',
                  child: UiProgressBar(value: row.mastery, small: true),
                ),
                const SizedBox(height: 4),
                Text(
                  '${row.correct} right out of ${row.answered} · ${row.accuracy.round()}% accurate',
                  style: AppText.body(size: 12, color: AppColors.ink500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Semantics(
            button: true,
            label: open ? 'Practise ${row.subject.name}' : 'Unlock ${row.subject.name} practice',
            child: ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openPath(
                  context,
                  features.linkFor(Feature.subjectPractice, '/app/play?subject_id=${row.subject.id}'),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!open) ...[const UiLockBadge(small: true), const SizedBox(width: 6)],
                      Text(
                        open ? 'Practise' : 'Unlock',
                        style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
