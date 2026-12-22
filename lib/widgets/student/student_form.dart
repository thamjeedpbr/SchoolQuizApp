// `components/student/StudentForm.vue` - add or edit a child. One form for
// both, because the fields are identical and two near-copies would drift.
//
// Exam category is not on the form on purpose: it follows from the class, and
// the server derives it. A dropdown would invite a contradiction.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../theme/tokens.dart';
import '../school/school_picker.dart';
import '../ui/ui.dart';
import 'child_details.dart';

/// The fields scroll; the actions stay pinned at the foot (the web's
/// `sticky bottom-0` bar). Place it in a height-bounded parent, such as a sheet.
class StudentForm extends StatefulWidget {
  const StudentForm({
    super.key,
    this.student,
    required this.pending,
    required this.errors,
    required this.onSubmit,
    required this.onCancel,
    this.error,
  });

  final Student? student;
  final bool pending;
  final Map<String, String> errors;
  final ValueChanged<Map<String, dynamic>> onSubmit;
  final VoidCallback onCancel;

  /// A failure that is not about one field, shown above the fields.
  final String? error;

  @override
  State<StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends State<StudentForm> {
  late final _name = TextEditingController(text: widget.student?.name ?? '');
  late int? _gradeId = widget.student?.grade?.id;
  late String _medium = widget.student?.mediumPreference ?? 'ml';
  late String _dob = widget.student?.dob ?? '';
  /// Only what the API accepts: an older "other" reads as not given.
  late String _gender = switch (widget.student?.gender) { 'female' => 'female', 'male' => 'male', _ => '' };
  late int? _schoolId = widget.student?.school?.id;
  late String? _schoolNameOther = widget.student?.schoolNameOther;
  int? _districtId;
  int? _subDistrictId;

  List<UiOption<int>> _gradeOptions = [];
  List<UiOption<String>> _mediumOptions = [];

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    final catalog = context.read<Catalog>();
    try {
      final results = await Future.wait([catalog.grades(), catalog.mediums()]);
      if (!mounted) return;
      setState(() {
        _gradeOptions = [for (final g in results[0] as List<Grade>) UiOption(g.id, 'Class ${g.number}')];
        _mediumOptions = [
          for (final m in results[1] as List<MediumOption>)
            UiOption(m.value, m.nativeLabel == m.label ? m.label : '${m.label} (${m.nativeLabel})'),
        ];
      });
    } catch (_) {
      // The pickers stay empty; the server's validation says what is missing.
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    widget.onSubmit({
      'name': _name.text.trim(),
      'grade_id': _gradeId,
      'medium_preference': _medium,
      // Empty means "not given", which is null on the wire.
      'dob': _dob.isEmpty ? null : _dob,
      'gender': _gender.isEmpty ? null : _gender,
      'school_id': _schoolId,
      'school_name_other': _schoolId != null ? null : _schoolNameOther,
      // Only sent when the parent actually browsed by district.
      'district_id': ?_districtId,
      'sub_district_id': ?_subDistrictId,
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.errors;
    final age = ageFrom(_dob);
    // Before the medium list loads, still show what the child has.
    final mediumOptions = _mediumOptions.isNotEmpty
        ? _mediumOptions
        : const [UiOption('ml', 'Malayalam'), UiOption('en', 'English')];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.error != null) ...[UiAlert(widget.error, tone: UiAlertTone.error), const SizedBox(height: 16)],
                UiField(
                  label: 'Name',
                  error: e['name'],
                  required: true,
                  child: UiInput(
                    controller: _name,
                    invalid: e['name'] != null,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.done,
                  ),
                ),
                const SizedBox(height: 16),
                UiField(
                  label: 'Class',
                  error: e['grade_id'],
                  hint: 'Changing the class also changes which scholarship board they compete on.',
                  required: true,
                  child: UiSelect<int>(
                    options: _gradeOptions,
                    value: _gradeId,
                    invalid: e['grade_id'] != null,
                    placeholder: 'Choose a class',
                    icon: '🎒',
                    onChanged: (v) => setState(() => _gradeId = v),
                  ),
                ),
                const SizedBox(height: 16),
                UiField(
                  label: 'Study in',
                  error: e['medium_preference'],
                  required: true,
                  child: UiSelect<String>(
                    options: mediumOptions,
                    value: _medium,
                    invalid: e['medium_preference'] != null,
                    icon: '🗣️',
                    title: 'Study in',
                    onChanged: (v) => setState(() => _medium = v),
                  ),
                ),
                const SizedBox(height: 16),
                // Optional, and said so: a child's details, asked once.
                UiField(
                  label: 'Date of birth',
                  error: e['dob'],
                  hint: age == null ? 'Optional.' : 'Age $age',
                  child: DobField(value: _dob, invalid: e['dob'] != null, onChanged: (v) => setState(() => _dob = v)),
                ),
                const SizedBox(height: 16),
                UiField(
                  label: 'Gender',
                  error: e['gender'],
                  hint: 'Optional.',
                  child: UiSelect<String>(
                    options: genderOptions,
                    value: _gender.isEmpty ? null : _gender,
                    invalid: e['gender'] != null,
                    placeholder: 'Prefer not to say',
                    icon: '🙂',
                    title: 'Gender',
                    onChanged: (v) => setState(() => _gender = v),
                  ),
                ),
                const SizedBox(height: 16),
                UiField(
                  label: 'School',
                  error: e['school_id'] ?? e['school_name_other'],
                  hint: 'Optional — but it is what puts them on the school and district boards.',
                  // The current school is passed in, never looked up: without
                  // it saving would silently drop it.
                  child: SchoolPicker(
                    value: _schoolId,
                    otherName: _schoolNameOther,
                    selected: widget.student?.school,
                    invalid: (e['school_id'] ?? e['school_name_other']) != null,
                    onChanged: (v) => setState(() => _schoolId = v),
                    onOtherNameChanged: (v) => setState(() => _schoolNameOther = v),
                    onDistrictChanged: (v) => setState(() => _districtId = v),
                    onSubDistrictChanged: (v) => setState(() => _subDistrictId = v),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Pinned, so Save is never somewhere a thumb only reaches after
        // flicking past the school picker.
        Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.ink100)),
          ),
          child: Row(
            children: [
              Expanded(
                child: UiButton(
                  label: widget.student != null ? 'Save changes' : 'Add this student',
                  block: true,
                  loading: widget.pending,
                  onPressed: _submit,
                ),
              ),
              const SizedBox(width: 12),
              UiButton(
                label: 'Cancel',
                variant: UiButtonVariant.ghost,
                disabled: widget.pending,
                onPressed: widget.onCancel,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
