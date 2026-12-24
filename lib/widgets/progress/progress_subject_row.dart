import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

/// One subject's report: how much of it was right, the marks, and the score -
/// the port of ProgressSubjectRow.vue.
///
/// The percentage leads and the bar draws that same percentage, so the two can
/// never seem to disagree.
class ProgressSubjectRow extends StatelessWidget {
  const ProgressSubjectRow({super.key, required this.row, this.last = false});
  final SubjectProgress row;

  /// The last row has no rule under it (`last:border-0`).
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.ink100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SubjectMark(subject: row.subject, size: 40, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  row.subject.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(size: 16, weight: FontWeight.w700, color: AppColors.ink800),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${row.accuracy.round()}%', style: AppText.display(size: 20, color: AppColors.brand700)),
                  Text(
                    'correct',
                    style: AppText.body(size: AppText.xs, weight: FontWeight.w600, color: AppColors.ink500, height: 1),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          UiProgressBar(value: row.accuracy),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _box('Marks', '${fmtNum(row.correct)} / ${fmtNum(row.answered)}', AppColors.brand50)),
              const SizedBox(width: 8),
              Expanded(
                child: _box('Score', '${fmtNum(row.points)} points', AppColors.accent300.withValues(alpha: 0.25)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _box(String label, String value, Color color) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(label, style: AppText.body(size: AppText.sm, weight: FontWeight.w600, color: AppColors.ink500)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: AppText.display(size: 16, color: AppColors.ink900)),
            ),
          ],
        ),
      );
}
