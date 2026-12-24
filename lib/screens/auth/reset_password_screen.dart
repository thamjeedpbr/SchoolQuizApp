// `pages/auth/reset-password.vue` - step two: the six-digit code and the new
// password.
//
// A successful reset signs every other device out and hands back a fresh token,
// so this screen ends on the dashboard rather than back at log in.

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.login, this.verification, this.fromWhatsapp = false});
  final String? login;

  /// Arrived from "Verify with WhatsApp": the number is already proven, so
  /// there is no code to type - only the new password.
  final String? verification;

  /// Opened from the "Reset password" button in our WhatsApp chat.
  final bool fromWhatsapp;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  // Carried over from the previous step, so the parent does not retype it.
  late final _login = TextEditingController(text: widget.login ?? '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _codeFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _pending = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    for (final c in [_login, _code, _password, _confirm]) {
      c.dispose();
    }
    for (final f in [_codeFocus, _passwordFocus, _confirmFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  String? get _verification => (widget.verification ?? '').isEmpty ? null : widget.verification;

  Future<void> _submit() async {
    if (_pending) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _pending = true;
      _error = null;
      _fieldErrors = {};
    });

    final auth = context.read<AuthService>();
    final router = GoRouter.of(context);

    try {
      await auth.resetPassword(
        login: _login.text.trim(),
        code: _verification == null ? _code.text.trim() : null,
        verification: _verification,
        password: _password.text,
        passwordConfirmation: _confirm.text,
      );
      TextInput.finishAutofillContext();
      router.go('/app');
    } on ApiError catch (e) {
      if (!mounted) return;
      final expired = _verification != null && e.code == 'INVALID_RESET_CODE';
      if (expired && widget.fromWhatsapp) {
        router.go('/auth/login?link=expired');
        return;
      }
      setState(() {
        _error = expired ? 'That check has expired. Please start again.' : e.message;
        _fieldErrors = apiFieldErrors(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginError = _fieldErrors['login'] ?? _fieldErrors['email'];

    return AuthLayout(
      child: AuthCard(
        title: 'Set a new password',
        lead: _verification != null
            ? 'Your number is checked. Choose a new password.'
            : 'Enter the code we sent you.',
        footer: AuthFooterLine(
          link: _verification != null ? 'Start again' : 'Send me a new code',
          onTap: () => context.canPop() ? context.pop() : context.go('/auth/forgot-password'),
        ),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
              if (_verification == null) ...[
                UiField(
                  label: 'Email or phone number',
                  error: loginError,
                  required: true,
                  child: UiInput(
                    controller: _login,
                    invalid: loginError != null,
                    placeholder: 'you@example.com or 9847012345',
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _codeFocus.requestFocus(),
                  ),
                ),
                const SizedBox(height: 16),
                UiField(
                  label: 'Six-digit code',
                  error: _fieldErrors['code'],
                  hint: 'It expires 15 minutes after it was sent, and stops working after five wrong tries.',
                  required: true,
                  child: UiInput(
                    controller: _code,
                    focusNode: _codeFocus,
                    invalid: _fieldErrors['code'] != null,
                    placeholder: '000000',
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    textAlign: TextAlign.center,
                    style: AppText.display(size: 24, color: AppColors.ink800).copyWith(letterSpacing: 9.6),
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _passwordFocus.requestFocus(),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              UiField(
                label: 'New password',
                error: _fieldErrors['password'],
                required: true,
                child: UiInput(
                  controller: _password,
                  focusNode: _passwordFocus,
                  invalid: _fieldErrors['password'] != null,
                  obscure: true,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _confirmFocus.requestFocus(),
                ),
              ),
              const SizedBox(height: 16),
              UiField(
                label: 'Confirm new password',
                required: true,
                child: UiInput(
                  controller: _confirm,
                  focusNode: _confirmFocus,
                  obscure: true,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Changing your password signs you out everywhere else.',
                style: AppText.body(size: AppText.sm, color: AppColors.ink500),
              ),
              const SizedBox(height: 16),
              UiButton(
                label: 'Change my password',
                size: UiButtonSize.lg,
                block: true,
                loading: _pending,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
