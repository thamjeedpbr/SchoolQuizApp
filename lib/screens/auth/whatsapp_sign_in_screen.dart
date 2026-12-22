// `pages/auth/whatsapp.vue` - where a button in our WhatsApp chat lands: "Open
// Hywill", "Subscribe", "Get certificate". The link carries a one-time proof
// that this phone messaged us (`r`), good for a couple of minutes, and where to
// go once signed in (`next`).

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../../widgets/ui/ui.dart';
import 'auth_layout.dart';

/// Only somewhere inside the app - the link must not lead to anywhere else.
@visibleForTesting
String safeNext(String? next) => next != null && RegExp(r'^/app(?:[/?#]|$)').hasMatch(next) ? next : '/app';

class WhatsappSignInScreen extends StatefulWidget {
  const WhatsappSignInScreen({super.key, this.reference, this.next});
  final String? reference;
  final String? next;

  @override
  State<WhatsappSignInScreen> createState() => _WhatsappSignInScreenState();
}

class _WhatsappSignInScreenState extends State<WhatsappSignInScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _signIn();
  }

  Future<void> _signIn() async {
    final reference = widget.reference ?? '';
    if (reference.isEmpty) {
      _failed = true;
      return;
    }

    final service = context.read<AuthService>();
    final store = context.read<AuthStore>();
    final router = GoRouter.of(context);

    try {
      // The refresh the app starts with carries the OLD token: landing after
      // this sign-in, it would put the old account back or sign the family out.
      await store.settled();
      await service.loginWithPhone(reference);
      router.go(store.student != null ? safeNext(widget.next) : '/app/profile');
    } catch (_) {
      // Expired, already used, or the account is not active - the family does
      // the same thing in every case: ask the chat for a new one.
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: _failed ? 'This link has expired' : 'Signing you in…',
        lead: _failed ? 'Each link from our WhatsApp works once, for a couple of minutes.' : 'One moment.',
        child: _failed
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    const TextSpan(children: [
                      TextSpan(text: 'Send '),
                      TextSpan(text: 'menu', style: TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: ' to us on WhatsApp for a new one - or log in here.'),
                    ]),
                    style: AppText.body(size: 16, color: AppColors.ink700),
                  ),
                  const SizedBox(height: 16),
                  UiButton(
                    label: 'Log in',
                    size: UiButtonSize.lg,
                    block: true,
                    onPressed: () => context.go('/auth/login'),
                  ),
                ],
              )
            : const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: UiSpinner(size: 32)),
              ),
      ),
    );
  }
}
