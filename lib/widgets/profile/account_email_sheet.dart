// "Add email" / "Change email" on the profile - `PATCH /auth/me`.
//
// Sign-up takes a WhatsApp number only, so an email is optional and added here.
// The current password is asked for because an email can reset the password:
// without it, a borrowed phone with the app open would be enough to take the
// account over.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../ui/english_input.dart';
import '../ui/ui.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[a-z]{2,}$', caseSensitive: false);

/// Resolves to a notice to show on the page, or null when dismissed.
Future<String?> showAccountEmailSheet(BuildContext context, {String? current}) => showUiSheet<String>(
  context,
  title: current == null ? 'Add an email' : 'Change your email',
  builder: (_) => _AccountEmailSheet(current: current),
);

class _AccountEmailSheet extends StatefulWidget {
  const _AccountEmailSheet({this.current});
  final String? current;

  @override
  State<_AccountEmailSheet> createState() => _AccountEmailSheetState();
}

class _AccountEmailSheetState extends State<_AccountEmailSheet> {
  late final _email = TextEditingController(text: widget.current ?? '');
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _pending = false;
  String? _error;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_pending) return;
    final email = _email.text.trim();

    final errors = <String, String>{
      if (email.isEmpty && widget.current == null) 'email': 'Please enter an email address.',
      if (email.isNotEmpty && !_emailPattern.hasMatch(email)) 'email': 'That does not look like an email address.',
      if (_password.text.isEmpty) 'current_password': 'Enter your password to confirm.',
    };
    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _error = null;
      });
      return;
    }

    setState(() {
      _pending = true;
      _errors = {};
      _error = null;
    });

    final auth = context.read<AuthService>();
    final nav = Navigator.of(context);

    try {
      // An emptied field removes the email; the WhatsApp number remains the login.
      await auth.updateEmail(email: email.isEmpty ? null : email, currentPassword: _password.text);
      nav.pop(email.isEmpty ? 'Your email was removed.' : 'Your email is saved.');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = {
          for (final entry in e.errors.entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.first,
        };
        if (_errors.isEmpty) _error = e.message;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Optional. An email is a second way to log in and to reset a forgotten password.',
          style: AppText.body(size: 14, color: AppColors.ink500),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[UiAlert(_error, tone: UiAlertTone.error), const SizedBox(height: 16)],
        UiField(
          label: 'Email address',
          error: _errors['email'],
          hint: widget.current == null ? null : 'Leave it empty to remove the email.',
          child: UiInput(
            controller: _email,
            english: const EnglishFormatter(),
            invalid: _errors['email'] != null,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
        ),
        const SizedBox(height: 16),
        UiField(
          label: 'Your password',
          error: _errors['current_password'],
          required: true,
          child: UiInput(
            controller: _password,
            focusNode: _passwordFocus,
            english: const EnglishFormatter(),
            invalid: _errors['current_password'] != null,
            obscure: true,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ),
        const SizedBox(height: 20),
        UiButton(label: 'Save', block: true, loading: _pending, onPressed: _save),
      ],
    );
  }
}
