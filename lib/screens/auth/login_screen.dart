// `pages/auth/login.vue`.

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../services/phone_verification.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/auth/phone_field.dart';
import '../../widgets/auth/phone_verify.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

enum _LoginMode { password, whatsapp }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.next, this.linkExpired = false});
  final String? next;

  /// Sent here by a WhatsApp link that was used already, or is over an hour old.
  final bool linkExpired;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _pending = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  /// Two ways in when phone verification is on: the password, or the WhatsApp
  /// number (a message to us, or a typed code - whichever the admin chose),
  /// which needs no password at all. With it off, only the password form shows.
  late final _verification = PhoneVerification(context.read<ApiClient>());
  String _method = 'off';
  _LoginMode _mode = _LoginMode.password;

  final _phone = TextEditingController();
  bool _phoneSubmitted = false;
  bool _phonePending = false;

  /// The verification under way, once the number is in. Null: the number form.
  PhoneVerificationStart? _started;

  @override
  void initState() {
    super.initState();
    _verification.method().then((m) {
      if (mounted) setState(() => _method = m);
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _login.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _pending = true;
      _error = null;
      _fieldErrors = {};
    });

    final auth = context.read<AuthService>();
    final store = context.read<AuthStore>();
    final router = GoRouter.of(context);

    try {
      await auth.login(_login.text.trim(), _password.text);
      TextInput.finishAutofillContext();
      _goIn(store, router);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _fieldErrors = apiFieldErrors(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  bool get _phoneAvailable => _method == 'otp' || _method == 'whatsapp';

  void _goIn(AuthStore store, GoRouter router) {
    // Back to wherever they were headed before the guard intervened. An
    // account with no children yet - a parent mid-signup - goes to add one
    // rather than to a dashboard that has nothing to show.
    final next = widget.next;
    final target = (next != null && next.startsWith('/app')) ? next : '/app';
    router.go(store.student != null ? target : '/app/profile');
  }

  /// One tap: check the number, open a verification and - in WhatsApp mode -
  /// go straight to WhatsApp with the message already written. The child only
  /// presses send there; this screen notices and signs them in.
  Future<void> _startPhone() async {
    if (_phonePending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _phoneSubmitted = true;
      _error = null;
    });
    if (mobileError(_phone.text, submitted: true) != null) return;

    setState(() => _phonePending = true);
    try {
      final started = await _verification.start(_phone.text, 'login');
      if (!mounted) return;
      // The next step opens WhatsApp itself, at once, and starts listening.
      setState(() => _started = started);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _phonePending = false);
    }
  }

  Future<void> _onPhoneVerified(String reference) async {
    final auth = context.read<AuthService>();
    final store = context.read<AuthStore>();
    final router = GoRouter.of(context);
    try {
      await auth.loginWithPhone(reference);
      _goIn(store, router);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _started = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Something went wrong. Please try again.';
        _started = null;
      });
    }
  }

  Widget _modeSwitch() {
    Widget tab(_LoginMode mode, String label) {
      final selected = _mode == mode;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            onTap: () => setState(() {
              _mode = mode;
              _error = null;
            }),
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected
                    ? const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))]
                    : null,
              ),
              child: Text(
                label,
                style: AppText.body(
                  size: 14,
                  weight: FontWeight.w700,
                  color: selected ? AppColors.brand700 : AppColors.ink500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          tab(_LoginMode.password, 'Password'),
          const SizedBox(width: 4),
          tab(_LoginMode.whatsapp, 'WhatsApp'),
        ],
      ),
    );
  }

  Widget _phoneForm() {
    final started = _started;
    if (started != null) {
      return PhoneVerifyStep(
        key: ValueKey(started.reference),
        phone: _phone.text,
        service: _verification,
        initial: started,
        launchNow: true,
        begin: () => _verification.start(_phone.text, 'login'),
        onVerified: _onPhoneVerified,
        onBack: () => setState(() => _started = null),
      );
    }

    final phoneError = mobileError(_phone.text, submitted: _phoneSubmitted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
        UiField(
          label: 'WhatsApp number',
          error: phoneError,
          hint: 'The number you signed up with.',
          required: true,
          child: UiInput(
            controller: _phone,
            invalid: phoneError != null,
            placeholder: '98470 00001',
            prefix: const CountryCodePrefix(),
            suffix: mobileTick(_phone.text),
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            textInputAction: TextInputAction.go,
            onChanged: (_) {
              cleanMobileField(_phone);
              setState(() {});
            },
            onSubmitted: (_) => _startPhone(),
          ),
        ),
        const SizedBox(height: 16),
        UiButton(
          label: _method == 'whatsapp' ? 'Send on WhatsApp' : 'Send me a code',
          size: UiButtonSize.lg,
          block: true,
          loading: _phonePending,
          onPressed: _startPhone,
        ),
        if (_method == 'whatsapp') ...[
          const SizedBox(height: 12),
          Text(
            'WhatsApp opens with a message already written. Press send, then come back here.',
            textAlign: TextAlign.center,
            style: AppText.body(size: AppText.sm, color: AppColors.ink600),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: 'Welcome back',
        lead: _mode == _LoginMode.whatsapp && _phoneAvailable
            ? 'Log in with your WhatsApp number. No password needed.'
            : 'Log in with your email address or phone number.',
        footer: AuthFooterLine(
          prefix: 'New here?',
          link: 'Create a free account',
          onTap: () => context.push('/auth/register'),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.linkExpired) ...[
              const UiAlert(
                'Each link from our WhatsApp works once, for one hour. Please log in here.',
                title: 'That link no longer works',
                tone: UiAlertTone.warning,
              ),
              const SizedBox(height: 20),
            ],
            if (_phoneAvailable) ...[_modeSwitch(), const SizedBox(height: 20)],
            if (_mode == _LoginMode.whatsapp && _phoneAvailable) _phoneForm() else _passwordForm(),
          ],
        ),
      ),
    );
  }

  Widget _passwordForm() {
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
          UiField(
            label: 'Email or phone number',
            error: _fieldErrors['login'],
            required: true,
            child: UiInput(
              controller: _login,
              invalid: _fieldErrors['login'] != null,
              placeholder: 'you@example.com or 9847012345',
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: 16),
          UiField(
            label: 'Password',
            error: _fieldErrors['password'],
            required: true,
            child: UiInput(
              controller: _password,
              focusNode: _passwordFocus,
              invalid: _fieldErrors['password'] != null,
              obscure: true,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: AuthLink(
              'Forgot your password?',
              weight: FontWeight.w600,
              onTap: () => context.push('/auth/forgot-password'),
            ),
          ),
          const SizedBox(height: 8),
          UiButton(label: 'Log in', size: UiButtonSize.lg, block: true, loading: _pending, onPressed: _submit),
        ],
      ),
    );
  }
}
