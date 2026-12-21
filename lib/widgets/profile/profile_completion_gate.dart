// `components/profile/ProfileCompletionGate.vue` - "Complete your profile", the
// one screen an older account cannot get past.
//
// Sign-up now asks for a WhatsApp number, a gender and a school (found by
// district, then sub district). Accounts made before that may lack any of them,
// and the server says which in `profile_missing` on the account and on the
// student. While either list has anything in it this sheet sits over the app
// and cannot be closed - the only ways out are to fill it in or to log out.
//
// Only the missing fields are asked for. A child who already has a school is
// not made to pick it again just because the WhatsApp number is missing.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/phone_verification.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../auth/phone_field.dart';
import '../auth/phone_verify.dart';
import '../school/school_cascade.dart';
import '../student/child_details.dart';
import '../ui/english_input.dart';
import '../ui/ui.dart';

/// What the gate has to ask for, from the account and the acting student.
class ProfileNeeds {
  const ProfileNeeds({this.phone = false, this.gender = false, this.school = false});

  factory ProfileNeeds.of(Account? account, Student? student) {
    final a = account?.profileMissing ?? const <String>[];
    final s = student?.profileMissing ?? const <String>[];
    return ProfileNeeds(
      phone: a.contains('phone'),
      gender: s.contains('gender'),
      school: s.contains('district') || s.contains('school'),
    );
  }

  final bool phone;
  final bool gender;
  final bool school;

  bool get any => phone || gender || school;
}

/// Wraps the signed-in app; covers it while anything is missing.
class ProfileCompletionGate extends StatefulWidget {
  const ProfileCompletionGate({super.key, required this.child, this.refreshOnMount = true});
  final Widget child;

  /// The shell's gate re-reads `auth/me` once; one stacked above it need not.
  final bool refreshOnMount;

  @override
  State<ProfileCompletionGate> createState() => _ProfileCompletionGateState();
}

class _ProfileCompletionGateState extends State<ProfileCompletionGate> {
  @override
  void initState() {
    super.initState();
    if (!widget.refreshOnMount) return;
    // The cached account may predate `profile_missing`; ask for a fresh one.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await context.read<AuthService>().refreshAccount();
      } catch (_) {
        // Offline or signed out: the gate simply does not show until we know.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final needs = ProfileNeeds.of(auth.account, auth.student);

    return Stack(
      children: [
        // Out of reach (and out of the accessibility tree) while the gate is up.
        ExcludeSemantics(excluding: needs.any, child: widget.child),
        if (needs.any)
          Positioned.fill(
            child: PopScope(
              canPop: false,
              child: _ProfileCompletionSheet(needs: needs, student: auth.student),
            ),
          ),
      ],
    );
  }
}

class _ProfileCompletionSheet extends StatefulWidget {
  const _ProfileCompletionSheet({required this.needs, required this.student});
  final ProfileNeeds needs;
  final Student? student;

  @override
  State<_ProfileCompletionSheet> createState() => _ProfileCompletionSheetState();
}

class _ProfileCompletionSheetState extends State<_ProfileCompletionSheet> {
  late final _verification = PhoneVerification(context.read<ApiClient>());
  final _phone = TextEditingController();
  final _password = TextEditingController();

  String _gender = '';
  SchoolChoice _school = const SchoolChoice();
  int? _prefilledFor;

  bool _submitted = false;
  bool _pending = false;
  String? _error;
  Map<String, String> _serverErrors = {};

  /// Proving the new number, when the admin has verification on.
  bool _verifying = false;

  /// A fresh verify step per attempt: a refused proof must not reuse a finished one.
  int _verifyAttempt = 0;
  String? _phoneReference;

  ProfileNeeds get _needs => widget.needs;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  @override
  void didUpdateWidget(_ProfileCompletionSheet old) {
    super.didUpdateWidget(old);
    _prefill();
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Start from what the student already has, so a half-done record is not wiped.
  void _prefill() {
    final s = widget.student;
    if (s == null || s.id == _prefilledFor) return;
    _prefilledFor = s.id;
    _gender = s.gender == 'female' || s.gender == 'male' ? s.gender! : '';
    _school = SchoolChoice(
      districtId: s.districtId,
      subDistrictId: s.subDistrictId,
      schoolId: s.school?.id,
      otherName: s.school == null ? s.schoolNameOther : null,
    );
  }

  Map<String, String> get _errors {
    final e = <String, String>{};

    if (_needs.phone) {
      final phoneError = mobileError(_phone.text, submitted: _submitted);
      if (phoneError != null) e['phone'] = phoneError;
    }

    if (_submitted) {
      if (_needs.phone && _password.text.isEmpty) e['current_password'] = 'Enter your password to confirm it is you.';
      if (_needs.gender && _gender.isEmpty) e['gender'] = 'Choose girl or boy.';
      if (_needs.school) {
        if (_school.districtId == null) e['district_id'] = 'Choose your district.';
        if (_school.subDistrictId == null) {
          e['sub_district_id'] = 'Choose your sub district.';
        } else if (_school.schoolId == null) {
          if (_school.otherName == null) {
            e['school_id'] = 'Choose your school, or pick "My school is not in this list".';
          } else if (_school.otherName!.trim().isEmpty) {
            e['school_name_other'] = "Please type your school's name.";
          }
        }
      }
    }

    return {...e, ..._serverErrors};
  }

  Future<void> _save() async {
    if (_pending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _serverErrors = {};
      _error = null;
    });

    if (_errors.isNotEmpty) {
      setState(() => _error = 'Please fill in the highlighted fields.');
      return;
    }

    // Prove the new number first, then come back here with the reference.
    if (_needs.phone && _phoneReference == null && await _verification.method() != 'off') {
      if (!mounted) return;
      setState(() {
        _verifying = true;
        _verifyAttempt++;
      });
      return;
    }

    await _send();
  }

  Future<void> _onPhoneVerified(String reference) async {
    setState(() {
      _phoneReference = reference;
      _verifying = false;
    });
    await _send();
  }

  Future<void> _send() async {
    final auth = context.read<AuthService>();
    final api = context.read<ApiClient>();
    final student = widget.student;
    final needs = _needs;
    setState(() => _pending = true);

    try {
      if (needs.phone) {
        await auth.updatePhone(phone: _phone.text, currentPassword: _password.text, verification: _phoneReference);
      }

      if (student != null && (needs.gender || needs.school)) {
        await api.patch(
          'students/${student.id}',
          body: {
            if (needs.gender) 'gender': _gender,
            if (needs.school) ...{
              'district_id': _school.districtId,
              'sub_district_id': _school.subDistrictId,
              'school_id': _school.schoolId,
              'school_name_other': _school.schoolId != null ? null : _school.otherName?.trim(),
            },
          },
        );
      }

      // Re-reads both lists; the gate goes away by itself once they are empty.
      await auth.refreshAccount();
      if (mounted) setState(() => _submitted = false);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'PHONE_NOT_VERIFIED') {
        setState(() {
          _phoneReference = null;
          _verifying = true;
          _verifyAttempt++;
        });
        return;
      }
      setState(() {
        _error = e.message;
        _serverErrors = {
          for (final entry in e.errors.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.first,
        };
      });
      // A saved number is saved; do not ask for it again on the retry.
      try {
        await auth.refreshAccount();
      } catch (_) {}
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);
    await auth.logout();
    router.go('/auth/login');
  }

  void _clearServer(List<String> keys) {
    for (final k in keys) {
      _serverErrors.remove(k);
    }
  }

  @override
  Widget build(BuildContext context) {
    final errors = _errors;
    final student = widget.student;
    const gap = SizedBox(height: 20);

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _verifying ? 'Verify your WhatsApp number' : 'Complete your profile',
                    style: AppText.display(size: 24, color: AppColors.ink900),
                  ),
                  const SizedBox(height: 16),
                  if (_verifying)
                    PhoneVerifyStep(
                      key: ValueKey(_verifyAttempt),
                      phone: _phone.text,
                      service: _verification,
                      begin: () => _verification.start(_phone.text, 'register'),
                      onVerified: _onPhoneVerified,
                      onBack: () => setState(() => _verifying = false),
                    )
                  else ...[
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'We need a few more details'),
                          if (student != null) ...[
                            const TextSpan(text: ' for '),
                            TextSpan(
                              text: student.name,
                              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink800),
                            ),
                          ],
                          const TextSpan(text: ' before you carry on. It only takes a minute.'),
                        ],
                      ),
                      style: AppText.body(size: 14, color: AppColors.ink600),
                    ),
                    gap,
                    if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), gap],
                    if (_needs.phone) ...[
                      UiField(
                        label: 'WhatsApp number',
                        error: errors['phone'],
                        hint: 'Indian numbers only. You can log in with it.',
                        required: true,
                        child: UiInput(
                          controller: _phone,
                          invalid: errors['phone'] != null,
                          placeholder: '98470 00001',
                          prefix: const CountryCodePrefix(),
                          suffix: mobileTick(_phone.text, serverError: _serverErrors['phone']),
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumberNational],
                          textInputAction: TextInputAction.next,
                          onChanged: (_) {
                            cleanMobileField(_phone);
                            setState(() {
                              _phoneReference = null;
                              _clearServer(['phone']);
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      UiField(
                        label: 'Your password',
                        error: errors['current_password'],
                        hint: 'To confirm it is you.',
                        required: true,
                        child: UiInput(
                          controller: _password,
                          english: const EnglishFormatter(),
                          invalid: errors['current_password'] != null,
                          obscure: true,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() => _clearServer(['current_password'])),
                        ),
                      ),
                      gap,
                    ],
                    if (_needs.gender) ...[
                      UiField(
                        label: 'Gender',
                        error: errors['gender'],
                        required: true,
                        child: GenderChoice(
                          value: _gender,
                          invalid: errors['gender'] != null,
                          onChanged: (v) => setState(() {
                            _gender = v;
                            _clearServer(['gender']);
                          }),
                        ),
                      ),
                      gap,
                    ],
                    if (_needs.school) ...[
                      SchoolCascade(
                        value: _school,
                        errors: errors,
                        onChanged: (v) => setState(() {
                          _school = v;
                          _clearServer(['district_id', 'sub_district_id', 'school_id', 'school_name_other']);
                        }),
                      ),
                      gap,
                    ],
                    UiButton(
                      label: 'Save and continue',
                      size: UiButtonSize.lg,
                      block: true,
                      loading: _pending,
                      onPressed: _save,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: _logout,
                        child: Text(
                          'Not now - log out',
                          style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink500),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
