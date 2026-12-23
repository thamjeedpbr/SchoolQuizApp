// `pages/auth/whatsapp.vue` - where a button in our WhatsApp chat lands: "Open
// Hywill", "Subscribe", "Get certificate". The link carries a one-time proof
// that this phone messaged us (`r`), good once and for an hour, and where to
// go once signed in (`next`).

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/auth_store.dart';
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
  @override
  void initState() {
    super.initState();
    _signIn();
  }

  Future<void> _signIn() async {
    final reference = widget.reference ?? '';
    final service = context.read<AuthService>();
    final store = context.read<AuthStore>();
    final router = GoRouter.of(context);

    try {
      // The refresh the app starts with carries the OLD token: landing after
      // this sign-in, it would put the old account back or sign the family out.
      await store.settled();
      if (reference.isEmpty) throw StateError('No reference in the link');
      await service.loginWithPhone(reference);
      router.go(store.student != null ? safeNext(widget.next) : '/app/profile');
    } catch (_) {
      // Expired, or already used. Tapped again on the phone it signed in, there
      // is nothing to do but open the app; anywhere else, log in.
      if (!mounted) return;
      final next = safeNext(widget.next);
      router.go(
        store.isSignedIn
            ? next
            : Uri(path: '/auth/login', queryParameters: {'link': 'expired', 'next': next}).toString(),
      );
    }
  }

  @override
  Widget build(BuildContext context) => const AuthLayout(
    child: AuthCard(
      title: 'Signing you in…',
      lead: 'One moment.',
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: UiSpinner(size: 32)),
      ),
    ),
  );
}
