// The sign-in shell - `layouts/auth.vue` + `components/auth/AuthCard.vue`.
//
// A centred card on a flat brand-600 background, the logo on a white plate
// above it. Deliberately spare: nothing to tap except the form. This is the
// app's first screen, so it owns the status bar colour and scrolls the focused
// field above the keyboard.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../theme/tokens.dart';
import '../../widgets/ui/ui.dart';

/// The flat purple page every auth screen sits on.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.brand600,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                // Header at the top, the card centred in what is left, and the
                // `pb-10` below it - spaceBetween over three children does that.
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: UiLogo(onDark: true, withTagline: true),
                    ),
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 448), child: child),
                    const SizedBox(height: 40),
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

/// The white panel: title, lead, form, footer link.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.title, this.lead, required this.child, this.footer});
  final String title;
  final String? lead;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: AppText.display(size: 24, color: AppColors.ink900))),
          if (lead != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(lead!, style: AppText.body(size: 14, color: AppColors.ink500)),
            ),
          const SizedBox(height: 24),
          child,
          if (footer != null)
            Container(
              margin: const EdgeInsets.only(top: 24),
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.ink100))),
              child: DefaultTextStyle.merge(
                textAlign: TextAlign.center,
                style: AppText.body(size: 14, color: AppColors.ink500),
                child: footer!,
              ),
            ),
        ],
      ),
    );
  }
}

/// An inline text link (`font-bold text-brand-700`), padded to a 44px target.
class AuthLink extends StatelessWidget {
  const AuthLink(this.text, {super.key, required this.onTap, this.weight = FontWeight.w700});
  final String text;
  final VoidCallback onTap;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
          child: Text(text, style: AppText.body(size: 14, weight: weight, color: AppColors.brand700)),
        ),
      ),
    );
  }
}

/// "New here? Create a free account" - prose and a link on one centred line.
class AuthFooterLine extends StatelessWidget {
  const AuthFooterLine({super.key, this.prefix, required this.link, required this.onTap});
  final String? prefix;
  final String link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (prefix != null) Text('$prefix ', style: AppText.body(size: 14, color: AppColors.ink500)),
        AuthLink(link, onTap: onTap),
      ],
    );
  }
}

/// The first message per field, as the Vue pages build `fieldErrors`.
Map<String, String> apiFieldErrors(ApiError e) => {
      for (final entry in e.errors.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value.first,
    };
