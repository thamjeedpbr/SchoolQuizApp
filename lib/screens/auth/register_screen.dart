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
import '../../services/phone_verification.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/auth/phone_field.dart';
import '../../widgets/auth/phone_verify.dart';
import '../../widgets/school/school_cascade.dart';
import '../../widgets/student/child_details.dart';
import '../../widgets/ui/english_input.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

/// The order the fields appear in: focus lands on the FIRST problem.
const _fieldOrder = [
  'phone',
  'name',
  'password',
  'password_confirmation',
  'student_name',
  'dob',
  'gender',
  'exam_category_id',
  'grade_id',
  'district_id',
  'sub_district_id',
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
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  final _focus = {
    for (final k in ['name', 'phone', 'password', 'password_confirmation', 'student_name', 'school_name_other'])
      k: FocusNode(),
  };
  final _keys = {for (final k in _fieldOrder) k: GlobalKey()};

  int? _gradeId;
  SchoolChoice _school = const SchoolChoice();
  String _dob = '';
  String _gender = '';

  /// Which exam - purely to scope the class list; never sent to the server.
  int? _examCategoryId;

  /// Required fields are only complained about once the form was submitted.
  bool _submitted = false;

  /// The number is asked for alone. The rest of the form shows once the server
  /// has said it is free, so nobody fills in a whole form to learn they have an
  /// account.
  bool _phoneDone = false;
  bool _checkingPhone = false;
  bool _phoneSubmitted = false;
  String _lastPhone = '';

  /// The form was filled in from a sign-up this phone left unfinished.
  bool _welcomeBack = false;

  List<Grade> _allGrades = [];
  List<ExamCategory> _categories = [];
  bool _loadFailed = false;

  bool _pending = false;
  String? _error;

  /// Proving the WhatsApp number, when the admin has phone verification on.
  /// The form stays mounted underneath, so nothing typed is lost on the way back.
  late final _verification = PhoneVerification(context.read<ApiClient>());
  bool _verifying = false;

  /// A fresh verify step per attempt: a refused proof must not reuse a finished one.
  int _verifyAttempt = 0;
  PhoneVerificationStart? _started;
  Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _studentName, _phone, _password, _confirm]) {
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
      // Set, not chosen: a class already filled in from a saved sign-up stays.
      if (lss != null) setState(() => _examCategoryId = lss.id);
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
  /// and autofill ("+91 98470 12345") are caught too. The field itself has no
  /// length limit on purpose: cutting a paste to ten characters first would
  /// turn "+91 98470 12345" into "+91 98470 " before the prefix was stripped.
  void _onPhone(String _) {
    cleanMobileField(_phone);
    final phone = _phone.text;
    if (phone == _lastPhone) return setState(() {});
    _lastPhone = phone;
    setState(() {
      // "Already in use" was about the number that was there before.
      _fieldErrors.remove('phone');
      _error = null;
      _phoneDone = false;
      _checkingPhone = false;
    });
    // Typed or pasted in full: checked without waiting for a tap on Continue.
    if (indianMobile.hasMatch(phone)) _checkPhone();
  }

  Future<void> _checkPhone() async {
    final phone = _phone.text;
    final auth = context.read<AuthService>();
    setState(() => _checkingPhone = true);

    var status = 'new';
    Map<String, dynamic>? saved;
    try {
      (:status, details: saved) = await auth.checkRegistrationPhone(phone);
    } catch (_) {
      // Not worth stopping anybody for: signing up checks the number again.
    }

    // The number was changed while we asked.
    if (!mounted || _phone.text != phone) return;

    if (status == 'registered') {
      setState(() {
        _checkingPhone = false;
        _fieldErrors = {'phone': 'This number is already in use. Log in, or use another number.'};
      });
      return;
    }

    setState(() {
      _checkingPhone = false;
      _phoneDone = true;
      _welcomeBack = saved != null;
      if (saved != null) _fill(saved);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus[_welcomeBack ? 'password' : 'name']!.requestFocus();
    });
  }

  void _fill(Map<String, dynamic> saved) {
    _name.text = asStr(saved['name']) ?? '';
    _studentName.text = asStr(saved['student_name']) ?? '';
    _gender = asStr(saved['gender']) ?? '';
    _dob = asStr(saved['dob']) ?? '';
    _gradeId = asIntOrNull(saved['grade_id']);
    _school = SchoolChoice(
      districtId: asIntOrNull(saved['district_id']),
      subDistrictId: asIntOrNull(saved['sub_district_id']),
      schoolId: asIntOrNull(saved['school_id']),
      otherName: asStr(saved['school_name_other']),
    );
    _password.clear();
    _confirm.clear();
  }

  Map<String, String> get _clientErrors {
    final errors = <String, String>{};
    final phone = _phone.text.trim();

    final phoneError = mobileError(phone, submitted: _submitted || _phoneSubmitted);
    if (phoneError != null) errors['phone'] = phoneError;

    if (!_phoneDone || !_submitted) return errors;

    if (_name.text.trim().isEmpty) errors['name'] = 'Please enter your name.';
    if (_studentName.text.trim().isEmpty) errors['student_name'] = "Please enter the student's name.";
    if (_password.text.length < 6) errors['password'] = 'At least 6 characters.';
    if (_password.text != _confirm.text) errors['password_confirmation'] = 'The two passwords do not match.';
    if (_examCategoryId == null) errors['exam_category_id'] = 'Choose which exam the student is preparing for.';
    if (_gender != 'female' && _gender != 'male') errors['gender'] = 'Choose girl or boy.';
    if (_gradeId == null) errors['grade_id'] = 'Choose the class the student is in.';
    if (_school.districtId == null) errors['district_id'] = 'Choose your district.';
    if (_school.subDistrictId == null) {
      errors['sub_district_id'] = 'Choose your sub district.';
    } else if (_school.notListed) {
      if (_school.otherName!.trim().isEmpty) errors['school_name_other'] = "Please type your school's name.";
    } else if (_school.schoolId == null) {
      errors['school_id'] = 'Choose your school, or pick "My school is not in this list".';
    }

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
    if (_pending || _checkingPhone) return;

    if (!_phoneDone) {
      setState(() => _phoneSubmitted = true);
      if (indianMobile.hasMatch(_phone.text)) return _checkPhone();
      return _focusFirstError();
    }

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
    setState(() => _error = null);

    setState(() => _pending = true);
    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);
    try {
      // Save the form and prove the number; the account follows from that.
      if (await _verification.method() != 'off') {
        try {
          final started = await auth.startRegistration(_payload());
          if (!mounted) return;
          setState(() {
            _started = started;
            _verifying = true;
            _verifyAttempt++;
          });
          return;
        } on ApiError catch (e) {
          // Switched off since this screen opened: sign up the plain way.
          if (e.code != 'PHONE_VERIFICATION_DISABLED') rethrow;
        }
      }
      await auth.register(_payload());
      TextInput.finishAutofillContext();
      router.go('/app');
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Map<String, dynamic> _payload() => {
    'name': _name.text.trim(),
    'student_name': _studentName.text.trim(),
    'phone': _phone.text.trim(),
    'password': _password.text,
    'password_confirmation': _confirm.text,
    'grade_id': _gradeId,
    // Always all three: the district and sub district, then either a school
    // from the list or the name of one that is missing from it.
    'district_id': _school.districtId,
    'sub_district_id': _school.subDistrictId,
    'school_id': _school.schoolId,
    'school_name_other': _school.schoolId != null ? null : _school.otherName?.trim(),
    'dob': _dob.isEmpty ? null : _dob,
    'gender': _gender,
    // Not asked for: every sign-up studies in Malayalam medium.
    'medium_preference': 'ml',
  };

  Future<void> _onPhoneVerified(String reference) async {
    final router = GoRouter.of(context);
    try {
      await context.read<AuthService>().finishRegistration(reference);
      TextInput.finishAutofillContext();
      router.go('/app');
    } catch (e) {
      if (mounted) setState(() => _verifying = false);
      _showError(e);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    setState(() {
      _error = e is ApiError ? e.message : 'Something went wrong. Please try again.';
      if (e is ApiError) _fieldErrors = apiFieldErrors(e);
    });
    // Usually "already registered" - take the parent to it.
    if (e is ApiError) _focusFirstError();
  }

  Widget _field(String key, Widget child) => KeyedSubtree(key: _keys[key], child: child);

  /// A section of the form, as a step: "Step 2 of 3", its name, and a line
  /// in three parts filled up to this one - how far down the form you are.
  Widget _legend(int step, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      header: true,
      label: 'Step $step of 3: $text',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 3; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= step ? AppColors.brand600 : AppColors.ink200,
                      borderRadius: AppRadii.pillBorder,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text('Step $step of 3', style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.brand700)),
          Text(text, style: AppText.display(size: 18, color: AppColors.ink900)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final errors = _errors;
    final age = ageFrom(_dob);
    const gap = SizedBox(height: 16);

    return AuthLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_verifying)
            AuthCard(
              title: 'Verify your WhatsApp number',
              lead: 'One quick step, then your account is ready.',
              child: PhoneVerifyStep(
                key: ValueKey(_verifyAttempt),
                phone: _phone.text,
                service: _verification,
                initial: _started,
                begin: () => context.read<AuthService>().startRegistration(_payload()),
                onVerified: _onPhoneVerified,
                onBack: () => setState(() => _verifying = false),
              ),
            ),
          Offstage(offstage: _verifying, child: _form(context, errors, age, gap)),
        ],
      ),
    );
  }

  Widget _form(BuildContext context, Map<String, String> errors, int? age, SizedBox gap) {
    return AuthCard(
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

            // --- 1. The parent, and how they will sign in ---------------
            _legend(1, 'Parent & login'),
            _field(
              'phone',
              UiField(
                label: 'WhatsApp number',
                error: errors['phone'],
                required: true,
                hint: 'You will log in with this number. Indian numbers only.',
                child: UiInput(
                  controller: _phone,
                  focusNode: _focus['phone'],
                  invalid: errors['phone'] != null,
                  placeholder: '98470 00001',
                  prefix: const CountryCodePrefix(),
                  suffix: mobileTick(_phone.text, serverError: _fieldErrors['phone']),
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  textInputAction: TextInputAction.next,
                  onChanged: _onPhone,
                  onSubmitted: (_) => _phoneDone ? _focus['name']!.requestFocus() : _submit(),
                ),
              ),
            ),
            if (_phoneDone) ...[
              gap,
              if (_welcomeBack) ...[
                const UiAlert(
                  'We kept what you typed last time. Check it, choose a password, and create the account.',
                  title: 'Welcome back!',
                  tone: UiAlertTone.success,
                ),
                gap,
              ],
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

              // --- 2. The child -----------------------------------------
              Container(
                margin: const EdgeInsets.only(top: 20),
                padding: const EdgeInsets.only(top: 20),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.ink100)),
                ),
                child: _legend(2, 'Student'),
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
                  child: DobField(
                    value: _dob,
                    invalid: errors['dob'] != null,
                    onChanged: (v) => setState(() => _dob = v),
                  ),
                ),
              ),
              gap,
              _field(
                'gender',
                UiField(
                  label: 'Gender',
                  error: errors['gender'],
                  required: true,
                  child: GenderChoice(
                    value: _gender,
                    invalid: errors['gender'] != null,
                    onChanged: (v) => setState(() {
                      _gender = v;
                      _fieldErrors.remove('gender');
                    }),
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
              // --- 3. The school ----------------------------------------
              Container(
                margin: const EdgeInsets.only(top: 20),
                padding: const EdgeInsets.only(top: 20),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.ink100)),
                ),
                child: _legend(3, 'School'),
              ),
              SchoolCascade(
                value: _school,
                errors: errors,
                fieldKeys: {
                  for (final k in ['district_id', 'sub_district_id', 'school_id', 'school_name_other']) k: _keys[k]!,
                },
                otherFocus: _focus['school_name_other'],
                onChanged: (v) => setState(() {
                  _school = v;
                  // A server message about the old choice no longer applies.
                  for (final k in ['district_id', 'sub_district_id', 'school_id', 'school_name_other']) {
                    _fieldErrors.remove(k);
                  }
                }),
              ),
            ],
            const SizedBox(height: 20),
            UiButton(
              label: _phoneDone ? 'Create my account' : 'Continue',
              size: UiButtonSize.lg,
              block: true,
              loading: _pending || _checkingPhone,
              onPressed: _submit,
            ),
          ],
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
            TextSpan(
              children: [
                const TextSpan(text: 'Which exam? '),
                TextSpan(
                  text: '*',
                  style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600),
                ),
              ],
            ),
            style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink700),
          ),
        ),
        LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final category in _categories) SizedBox(width: w, child: _examButton(category))],
            );
          },
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: AppText.body(size: 14, weight: FontWeight.w500, color: AppColors.wrong600),
            ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: border),
          ),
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
                      Text(
                        'Coming soon',
                        style: AppText.body(size: AppText.xs, weight: FontWeight.w600, color: AppColors.ink500),
                      ),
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
