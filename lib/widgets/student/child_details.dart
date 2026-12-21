// Small pieces shared by the register form and StudentForm: the gender options,
// the date-of-birth field and the age worked out from it.

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../ui/ui.dart';

const genderOptions = [
  UiOption('female', 'Girl'),
  UiOption('male', 'Boy'),
  UiOption('other', 'Prefer not to say'),
];

DateTime? _parse(String dob) => dob.isEmpty ? null : DateTime.tryParse(dob);

/// Shown, never asked for: an age field is right for a year and wrong after.
int? ageFrom(String dob) {
  final born = _parse(dob);
  if (born == null) return null;

  final today = DateTime.now();
  var years = today.year - born.year;
  final months = today.month - born.month;
  if (months < 0 || (months == 0 && today.day < born.day)) years -= 1;

  return years >= 0 && years < 120 ? years : null;
}

/// The `type="date"` input: a field that opens the platform date picker.
/// Nothing later than today, nobody older than the oldest plausible pupil.
/// [value] and [onChanged] use `YYYY-MM-DD`, '' for "not given".
class DobField extends StatelessWidget {
  const DobField({super.key, required this.value, required this.onChanged, this.invalid = false});
  final String value;
  final ValueChanged<String> onChanged;
  final bool invalid;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final last = DateTime(now.year, now.month, now.day);
    final first = DateTime(now.year - 25);
    var initial = _parse(value) ?? DateTime(now.year - 9, 6, 1);
    if (initial.isAfter(last)) initial = last;
    if (initial.isBefore(first)) initial = first;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      initialEntryMode: DatePickerEntryMode.calendar,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked != null) onChanged(DateFormat('yyyy-MM-dd').format(picked));
  }

  @override
  Widget build(BuildContext context) {
    final date = _parse(value);

    return Semantics(
      button: true,
      label: 'Date of birth',
      value: date == null ? null : DateFormat('d MMMM yyyy').format(date),
      child: Pressable(
        scale: 0.99,
        onTap: () => _pick(context),
        child: Container(
          height: 50,
          padding: const EdgeInsets.only(left: 16, right: 6),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: invalid ? AppColors.wrong500 : AppColors.ink200),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  date == null ? 'dd/mm/yyyy' : DateFormat('dd/MM/yyyy').format(date),
                  style: AppText.body(size: 16, weight: FontWeight.w600, color: date == null ? AppColors.ink400 : AppColors.ink800),
                ),
              ),
              if (date != null)
                Semantics(
                  button: true,
                  label: 'Clear date of birth',
                  child: InkResponse(
                    radius: 20,
                    onTap: () => onChanged(''),
                    child: const SizedBox(
                      width: 40,
                      height: 44,
                      child: Icon(Icons.close_rounded, size: 18, color: AppColors.ink400),
                    ),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.ink400),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Girl / Boy as two buttons side by side - one tap, no sheet to open.
class GenderChoice extends StatelessWidget {
  const GenderChoice({super.key, required this.value, required this.onChanged, this.invalid = false});
  final String value;
  final ValueChanged<String> onChanged;
  final bool invalid;

  static const _options = [('female', 'Girl', '👧'), ('male', 'Boy', '👦')];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, (key, label, emoji)) in _options.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _option(key, label, emoji)),
        ],
      ],
    );
  }

  Widget _option(String key, String label, String emoji) {
    final selected = value == key;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      child: Material(
        color: selected ? AppColors.brand50 : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? AppColors.brand600 : (invalid ? AppColors.wrong500 : AppColors.ink200),
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(key),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Emoji(emoji, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: AppText.body(
                      size: 16,
                      weight: FontWeight.w700,
                      color: selected ? AppColors.brand700 : AppColors.ink800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
