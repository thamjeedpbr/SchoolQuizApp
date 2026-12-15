// `pages/auth/register.vue`.
//
// Registration creates the account AND its first child in one go - that is how
// the API works, and the right shape for a parent signing one child up. The
// form is split in two: who is signing in, then who is studying.

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/school/school_picker.dart';
import '../../widgets/student/child_details.dart';
import '../../widgets/ui/english_input.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[a-z]{2,}$', caseSensitive: false);

/// Indian mobiles are ten digits and always start 6, 7, 8 or 9.
final _indianMobile = RegExp(r'^[6-9]\d{9}$');

/// Strips +91, 0091 or a leading 0 - the same normalisation the server does.
String _bareMobile(String value) {
  final digits = value.replaceAll(RegExp(r'\D+'), '');
  for (final prefix in ['0091', '91', '0']) {
    if (digits.length == prefix.length + 10 && digits.startsWith(prefix)) return digits.substring(prefix.length);
  }
  return digits;
}

/// The order the fields appear in: focus lands on the FIRST problem.
const _fieldOrder = [
  'name',
  'email',
  'phone',
  'password',
  'password_confirmation',
  'student_name',
  'dob',
  'gender',
  'exam_category_id',
  'grade_id',
  'school_id',
  'school_name_other',
];

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _studentName = TextEditingController();
  final _emailCtl = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  final _focus = {
    for (final k in ['name', 'email', 'phone', 'password', 'password_confirmation', 'student_name']) k: FocusNode(),
  };
  final _keys = {for (final k in _fieldOrder) k: GlobalKey()};

  int? _gradeId;
  int? _schoolId;
  String? _schoolNameOther;
  int? _districtId;
  int? _subDistrictId;
  String _dob = '';
  String _gender = '';

  /// Which exam - purely to scope the class list; never sent to the server.
  int? _examCategoryId;

  /// Required fields are only complained about once the form was submitted.
  bool _submitted = false;

  List<Grade> _allGrades = [];
  List<ExamCategory> _categories = [];
  bool _loadFailed = false;

  bool _pending = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _studentName, _emailCtl, _phone, _password, _confirm]) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final catalog = context.read<Catalog>();
    try {
      final results = await Future.wait([catalog.grades(), catalog.examCategories()]);
      if (!mounted) return;
      setState(() {
        _allGrades = results[0] as List<Grade>;
        _categories = results[1] as List<ExamCategory>;
      });
      // LSS is the only exam offered for now, so it is chosen for the parent.
      final lss = _categories.where(_isAvailable).firstOrNull;
      if (lss != null) _chooseExamCategory(lss);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// Only LSS can be chosen for now; every other exam shows as "coming soon".
  bool _isAvailable(ExamCategory c) => c.code == 'LSS' && c.isPublished;

  void _chooseExamCategory(ExamCategory c) {
    if (!_isAvailable(c)) return;
    setState(() {
      _examCategoryId = c.id;
      // A class from the previous exam's range would silently carry over.
      _gradeId = null;
    });
  }

  List<UiOption<int>> get _gradeOptions {
    final category = _categories.where((c) => c.id == _examCategoryId).firstOrNull;
    final scoped = category?.grades ?? _allGrades;
    return [for (final g in scoped) UiOption(g.id, 'Class ${g.number}')];
  }

  /// The field only ever holds ten digits - cleaned on the value, so paste
  /// and autofill ("+91 98470 12345") are caught too.
  void _onPhone(String value) {
    final cleaned = _bareMobile(value);
    final trimmed = cleaned.length > 10 ? cleaned.substring(0, 10) : cleaned;
    if (trimmed != value) {
      _phone.value = TextEditingValue(text: trimmed, selection: TextSelection.collapsed(offset: trimmed.length));
    }
    setState(() {});
  }

  Map<String, String> get _clientErrors {
    final errors = <String, String>{};
    final email = _emailCtl.text.trim();
    final phone = _phone.text.trim();

    if (email.isNotEmpty && !_email.hasMatch(email)) errors['email'] = 'That does not look like an email address.';
    if (phone.isNotEmpty && !_indianMobile.hasMatch(phone)) {
      errors['phone'] = 'Enter a 10-digit Indian mobile number, starting 6, 7, 8 or 9.';
    }

    if (!_submitted) return errors;

    if (_name.text.trim().isEmpty) errors['name'] = 'Please enter your name.';
    if (_studentName.text.trim().isEmpty) errors['student_name'] = "Please enter the student's name.";
    if (email.isEmpty && phone.isEmpty) {
      errors['email'] ??= 'Enter an email address or a WhatsApp number.';
      errors['phone'] ??= 'Enter a WhatsApp number or an email address.';
    }
    if (_password.text.length < 6) errors['password'] = 'At least 6 characters.';
    if (_password.text != _confirm.text) errors['password_confirmation'] = 'The two passwords do not match.';
    if (_examCategoryId == null) errors['exam_category_id'] = 'Choose which exam the student is preparing for.';
    if (_gradeId == null) errors['grade_id'] = 'Choose the class the student is in.';

    return errors;
  }

  /// Server messages win: they know things the browser cannot.
  Map<String, String> get _errors => {..._clientErrors, ..._fieldErrors};

  /// Brings the first field with a message into view, and puts the cursor in it.
  void _focusFirstError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final errors = _errors;
      final first = _fieldOrder.where((k) => errors[k] != null).firstOrNull;
      if (first == null) return;

      final ctx = _keys[first]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3);
      final node = _focus[first];
      if (node != null) {
        node.requestFocus();
      } else {
        FocusScope.of(context).unfocus();
      }
    });
  }

  Future<void> _submit() async {
    if (_pending) return;

    setState(() {
      _submitted = true;
      _fieldErrors = {};
    });

    if (_clientErrors.isNotEmpty) {
      setState(() => _error = 'Please check the highlighted fields.');
      _focusFirstError();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _pending = true;
      _error = null;
    });

    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);
    String? orNull(String s) => s.trim().isEmpty ? null : s.trim();

    try {
      await auth.register({
        'name': _name.text.trim(),
        'student_name': _studentName.text.trim(),
        'email': orNull(_emailCtl.text),
        'phone': orNull(_phone.text),
        'password': _password.text,
        'password_confirmation': _confirm.text,
        'grade_id': _gradeId,
        'school_id': _schoolId,
        'school_name_other': _schoolId != null ? null : _schoolNameOther,
        // Only meaningful without a school; the server ignores them otherwise.
        'district_id': _districtId,
        'sub_district_id': _subDistrictId,
        'dob': _dob.isEmpty ? null : _dob,
        'gender': _gender.isEmpty ? null : _gender,
        // Not asked for: every sign-up studies in Malayalam medium.
        'medium_preference': 'ml',
      });
      TextInput.finishAutofillContext();
      router.go('/app');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _fieldErrors = apiFieldErrors(e);
      });
      // Usually "already registered" - take the parent to it.
      _focusFirstError();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Widget _field(String key, Widget child) => KeyedSubtree(key: _keys[key], child: child);

  Widget _legend(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text.toUpperCase(),
          style: AppText.body(size: 14, weight: FontWeight.w800, color: AppColors.ink400).copyWith(letterSpacing: 0.35),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final errors = _errors;
    final age = ageFrom(_dob);
    const gap = SizedBox(height: 16);

    return AuthLayout(
      child: AuthCard(
        title: 'Create your free account',
        lead: 'One account is for one student. Please type in English.',
        footer: AuthFooterLine(
          prefix: 'Already have an account?',
          link: 'Log in',
          onTap: () => context.canPop() ? context.pop() : context.go('/auth/login'),
        ),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 20)],
              if (_loadFailed) ...[
                const UiAlert(
                  'We could not load the class list. Check your connection and reload the page.',
                  tone: UiAlertTone.warning,
                ),
                const SizedBox(height: 20),
              ],

              // --- Who is signing in -------------------------------------
              _legend('Who is signing in'),
              _field(
                'name',
                UiField(
                  label: 'Parent name',
                  hint: 'English capital letters. We change small letters for you.',
                  error: errors['name'],
                  required: true,
                  child: UiInput(
                    controller: _name,
                    english: const EnglishFormatter(capitals: true),
                    focusNode: _focus['name'],
                    invalid: errors['name'] != null,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _focus['email']!.requestFocus(),
                  ),
                ),
              ),
              gap,
              _field(
                'email',
                UiField(
                  label: 'Email address',
                  error: errors['email'],
                  hint: 'Either an email or a WhatsApp number. Only an email can reset a forgotten password.',
                  child: UiInput(
                    controller: _emailCtl,
                    english: const EnglishFormatter(),
                    focusNode: _focus['email'],
                    invalid: errors['email'] != null,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _focus['phone']!.requestFocus(),
                  ),
                ),
              ),
              gap,
              _field(
                'phone',
                UiField(
                  label: 'WhatsApp number',
                  error: errors['phone'],
                  hint: "10 digits, no country code. We use WhatsApp to reach you about the student's account.",
                  child: UiInput(
                    controller: _phone,
                    focusNode: _focus['phone'],
                    invalid: errors['phone'] != null,
                    placeholder: '9847000001',
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumberNational],
                    textInputAction: TextInputAction.next,
                    onChanged: _onPhone,
                    onSubmitted: (_) => _focus['password']!.requestFocus(),
                  ),
                ),
              ),
              gap,
              _field(
                'password',
                UiField(
                  label: 'Password',
                  error: errors['password'],
                  hint: 'At least 6 characters.',
                  required: true,
                  child: UiInput(
                    controller: _password,
                    english: const EnglishFormatter(),
                    focusNode: _focus['password'],
                    invalid: errors['password'] != null,
                    obscure: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _focus['password_confirmation']!.requestFocus(),
                  ),
                ),
              ),
              gap,
              _field(
                'password_confirmation',
                UiField(
                  label: 'Confirm password',
                  error: errors['password_confirmation'],
                  required: true,
                  child: UiInput(
                    controller: _confirm,
                    english: const EnglishFormatter(),
                    focusNode: _focus['password_confirmation'],
                    invalid: errors['password_confirmation'] != null,
                    obscure: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _focus['student_name']!.requestFocus(),
                  ),
                ),
              ),

              // --- Who is studying ---------------------------------------
              Container(
                margin: const EdgeInsets.only(top: 20),
                padding: const EdgeInsets.only(top: 20),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
                child: _legend('Who is studying'),
              ),
              _field(
                'student_name',
                UiField(
                  label: 'Student name',
                  error: errors['student_name'],
                  hint: 'English capital letters. This name shows on the profile and leaderboards.',
                  required: true,
                  child: UiInput(
                    controller: _studentName,
                    english: const EnglishFormatter(capitals: true),
                    focusNode: _focus['student_name'],
                    invalid: errors['student_name'] != null,
                    textInputAction: TextInputAction.done,
                  ),
                ),
              ),
              gap,
              _field(
                'dob',
                UiField(
                  label: 'Date of birth',
                  error: errors['dob'],
                  hint: age == null ? 'Optional.' : 'Age $age',
                  child: DobField(value: _dob, invalid: errors['dob'] != null, onChanged: (v) => setState(() => _dob = v)),
                ),
              ),
              gap,
              _field(
                'gender',
                UiField(
                  label: 'Gender',
                  error: errors['gender'],
                  hint: 'Optional.',
                  child: UiSelect<String>(
                    options: genderOptions,
                    value: _gender.isEmpty ? null : _gender,
                    invalid: errors['gender'] != null,
                    placeholder: 'Prefer not to say',
                    icon: '🙂',
                    title: 'Gender',
                    onChanged: (v) => setState(() => _gender = v),
                  ),
                ),
              ),
              gap,
              _field('exam_category_id', _examPicker(errors['exam_category_id'])),
              gap,
              _field(
                'grade_id',
                UiField(
                  label: 'Class',
                  error: errors['grade_id'],
                  required: true,
                  child: UiSelect<int>(
                    options: _gradeOptions,
                    value: _gradeId,
                    invalid: errors['grade_id'] != null,
                    disabled: _examCategoryId == null,
                    placeholder: _examCategoryId != null ? 'Choose a class' : 'Choose an exam first',
                    icon: '🎒',
                    onChanged: (v) => setState(() => _gradeId = v),
                  ),
                ),
              ),
              gap,
              _field(
                'school_id',
                KeyedSubtree(
                  key: _keys['school_name_other'],
                  child: UiField(
                    label: 'School',
                    error: errors['school_id'] ?? errors['school_name_other'],
                    hint: 'Optional. Adding a school unlocks the school, sub-district and district leaderboards.',
                    child: SchoolPicker(
                      capitals: true,
                      value: _schoolId,
                      otherName: _schoolNameOther,
                      invalid: (errors['school_id'] ?? errors['school_name_other']) != null,
                      onChanged: (v) => setState(() => _schoolId = v),
                      onOtherNameChanged: (v) => setState(() => _schoolNameOther = v),
                      onDistrictChanged: (v) => _districtId = v,
                      onSubDistrictChanged: (v) => _subDistrictId = v,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              UiButton(label: 'Create my account', size: UiButtonSize.lg, block: true, loading: _pending, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }

  Widget _examPicker(String? error) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Which exam? '),
              TextSpan(text: '*', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600)),
            ]),
            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink700),
          ),
        ),
        LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final category in _categories) SizedBox(width: w, child: _examButton(category)),
              ],
            );
          },
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(error, style: AppText.body(size: 14, weight: FontWeight.w500, color: AppColors.wrong600)),
          ),
      ],
    );
  }

  Widget _examButton(ExamCategory category) {
    final available = _isAvailable(category);
    final selected = _examCategoryId == category.id;

    final (Color bg, Color border) = selected
        ? (AppColors.brand50, AppColors.brand600)
        : available
            ? (AppColors.white, AppColors.ink200)
            : (AppColors.ink50, AppColors.ink100);

    return Semantics(
      button: true,
      selected: selected,
      enabled: available,
      child: Opacity(
        opacity: available ? 1 : 0.6,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: available ? () => _chooseExamCategory(category) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      category.shortName ?? category.name,
                      textAlign: TextAlign.center,
                      style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink800),
                    ),
                    if (!available) ...[
                      const SizedBox(height: 4),
                      Text('Coming soon', style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.ink500)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
