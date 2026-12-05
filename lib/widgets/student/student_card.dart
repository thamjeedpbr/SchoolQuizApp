// `components/student/StudentCard.vue` - one child on the account.
//
// "Switch to" asks the server for a token bound to that child - not a local
// selection. That is why two siblings can never see each other's data.

import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../shared.dart';
import '../ui/ui.dart';

class StudentCard extends StatelessWidget {
  const StudentCard({
    super.key,
    required this.student,
    required this.active,
    required this.switching,
    required this.onSwitch,
    required this.onEdit,
  });

  final Student student;
  final bool active;
  final bool switching;
  final VoidCallback onSwitch;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = student;
    final facts = [
      'Class ${s.grade?.number ?? '—'}',
      s.mediumPreference == 'ml' ? 'Malayalam' : 'English',
      if (s.examCategory != null) s.examCategory!.name,
    ].join(' · ');

    return Container(
      foregroundDecoration: active
          ? BoxDecoration(borderRadius: AppRadii.cardBorder, border: Border.all(color: AppColors.brand500, width: 2))
          : null,
      child: UiCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                UiAvatar(name: s.name, gender: s.gender),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              s.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(size: 18, weight: FontWeight.w700, color: AppColors.ink900),
                            ),
                          ),
                          if (active) ...[const SizedBox(width: 8), const UiChip('Answering now', tone: UiTone.brand)],
                        ],
                      ),
                      Text(facts, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(size: 14, color: AppColors.ink500)),
                      Text(
                        s.school?.nameEn ?? s.schoolNameOther ?? 'No school set',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 12, color: AppColors.ink400),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.only(top: 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(child: UiStatTile(value: fmtNum(s.progress.pointsTotal), label: 'Points', muted: true)),
                        const SizedBox(width: 16),
                        Flexible(child: UiStatTile(value: '${s.progress.level}', label: 'Level', muted: true)),
                        const SizedBox(width: 16),
                        Flexible(child: UiStatTile(value: '${s.progress.streakCurrent}', label: 'Streak', muted: true)),
                      ],
                    ),
                  ),
                  UiButton(label: 'Edit', variant: UiButtonVariant.ghost, size: UiButtonSize.sm, onPressed: onEdit),
                  if (!active) ...[
                    const SizedBox(width: 8),
                    UiButton(label: 'Switch to', size: UiButtonSize.sm, loading: switching, onPressed: onSwitch),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
