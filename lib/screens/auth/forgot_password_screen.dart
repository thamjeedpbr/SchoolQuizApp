// `pages/auth/forgot-password.vue` - step one of the reset.
//
// The server answers identically whether or not the account exists, except for
// the two outcomes it names (not registered, not on WhatsApp), so the parent
// gets the problem they can act on instead of a code that never arrives.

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

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _login = TextEditingController();

  bool _pending = false;
  bool _sent = false;
  String? _error;
  String? _fieldError;

  /// `not_registered` | `not_on_whatsapp` | null.
  String? _outcome;

  /// Set when the server asks for "Verify with WhatsApp" instead of sending a code.
  PhoneVerificationStart? _verification;
  late final _phoneService = PhoneVerification(context.read<ApiClient>());

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _pending = true;
      _error = null;
      _fieldError = null;
      _outcome = null;
    });

    final auth = context.read<AuthService>();

    try {
      final result = await auth.requestPasswordReset(_login.text.trim());
      if (!mounted) return;

      setState(() {
        if (result.delivery == 'not_registered' || result.delivery == 'not_on_whatsapp') {
          _outcome = result.delivery;
        } else if (result.verification != null) {
          _verification = result.verification;
        } else {
          _sent = true;
        }
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      // A malformed number or address is a field-level problem, not a failure.
      setState(() {
        _fieldError = e.fieldError('login');
        _error = _fieldError != null ? null : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  /// "Start again" in the WhatsApp step asks for a fresh verification.
  Future<PhoneVerificationStart> _restart() async {
    final next = (await context.read<AuthService>().requestPasswordReset(_login.text.trim())).verification;
    if (next == null) throw StateError('Verification is no longer available.');
    return next;
  }

  void _verified(String reference) {
    // Back from the next screen lands on the form, not on a spent check.
    setState(() => _verification = null);
    context.push(
      Uri(path: '/auth/reset-password', queryParameters: {'login': _login.text.trim(), 'verification': reference})
          .toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final verification = _verification;

    return AuthLayout(
      child: AuthCard(
        title: 'Forgot your password?',
        lead: verification != null
            ? 'Check it is your number by sending us a WhatsApp message.'
            : 'Enter your email address or phone number and we will send a reset code.',
        footer: AuthFooterLine(
          link: 'Back to log in',
          onTap: () => context.canPop() ? context.pop() : context.go('/auth/login'),
        ),
        child: verification != null
            ? PhoneVerifyStep(
                phone: bareMobile(_login.text.trim()),
                service: _phoneService,
                initial: verification,
                begin: _restart,
                onVerified: _verified,
                onBack: () => setState(() => _verification = null),
              )
            : _sent
                ? _sentView()
                : _form(),
      ),
    );
  }

  Widget _sentView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UiAlert(
          'We have sent a reset link to your email, or a six-digit code on WhatsApp if you signed '
          'up with a phone number. It expires in 15 minutes.',
          tone: UiAlertTone.success,
          title: 'Check your messages',
        ),
        const SizedBox(height: 20),
        Text(
          'Nothing after a minute or two? Check your spam folder, then ask for a new one.',
          style: AppText.body(size: 14, color: AppColors.ink500),
        ),
        const SizedBox(height: 20),
        UiButton(
          label: 'I have a code',
          size: UiButtonSize.lg,
          block: true,
          onPressed: () => context.push(
            Uri(path: '/auth/reset-password', queryParameters: {'login': _login.text.trim()}).toString(),
          ),
        ),
      ],
    );
  }

  Widget _form() {
    final warn = AppText.body(size: 14, color: AppColors.accent600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
        if (_outcome == 'not_registered') ...[
          UiAlert(
            null,
            tone: UiAlertTone.warning,
            title: 'We could not find that account',
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('No account uses that email address or number. ', style: warn),
                GestureDetector(
                  onTap: () => context.push('/auth/register'),
                  child: Text(
                    'Create one',
                    style: warn.copyWith(fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                  ),
                ),
                Text('?', style: warn),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else if (_outcome == 'not_on_whatsapp') ...[
          const UiAlert(
            'The account exists, but we cannot message that number. Check the digits, or use the '
            'email address on the account instead.',
            tone: UiAlertTone.warning,
            title: 'That number is not on WhatsApp',
          ),
          const SizedBox(height: 16),
        ],
        UiField(
          label: 'Email or phone number',
          error: _fieldError,
          required: true,
          child: UiInput(
            controller: _login,
            invalid: _fieldError != null,
            placeholder: 'you@example.com or 9847012345',
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: 16),
        UiButton(label: 'Send me a code', size: UiButtonSize.lg, block: true, loading: _pending, onPressed: _submit),
      ],
    );
  }
}
