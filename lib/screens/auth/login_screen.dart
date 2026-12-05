// `pages/auth/login.vue`.

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../state/auth_store.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.next});
  final String? next;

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

  @override
  void dispose() {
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

      // Back to wherever they were headed before the guard intervened. An
      // account with no children yet - a parent mid-signup - goes to add one
      // rather than to a dashboard that has nothing to show.
      final next = widget.next;
      final target = (next != null && next.startsWith('/app')) ? next : '/app';
      router.go(store.student != null ? target : '/app/profile');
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

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: 'Welcome back',
        lead: 'Log in with your email address or phone number.',
        footer: AuthFooterLine(
          prefix: 'New here?',
          link: 'Create a free account',
          onTap: () => context.push('/auth/register'),
        ),
        child: AutofillGroup(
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
        ),
      ),
    );
  }
}
