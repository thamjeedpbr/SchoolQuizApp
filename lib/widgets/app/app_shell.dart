import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../services/app_update.dart';
import '../../state/auth_store.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

class NavItem {
  const NavItem(this.label, this.to, this.icon);
  final String label;
  final String to;

  /// SVG path data (24x24 viewBox, stroked), as in `useAppNav()`.
  final String icon;
}

/// The signed-in app's five destinations - Journey in the middle, the thumb's
/// home position. Tutorial lives in Profile.
const appNav = <NavItem>[
  NavItem('Home', '/app', 'M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z'),
  NavItem('Quizzes', '/app/quizzes',
      'M7 8h10a4 4 0 0 1 4 4v1a4 4 0 0 1-4 4h-1l-2-2H10l-2 2H7a4 4 0 0 1-4-4v-1a4 4 0 0 1 4-4Zm1 3v3m-1.5-1.5h3M16 12h.01M18 14h.01'),
  NavItem('Journey', '/app/journey', 'M9 4 3 6.5v13L9 17m0-13 6 3m-6-3v13m6-10 6-2.5v13L15 20m0-13v13m-6-3 6 3'),
  NavItem('Ranks', '/app/leaderboards',
      'M8 21h8m-4-4v4M7 4h10v5a5 5 0 0 1-10 0V4Zm10 1h2.5a1.5 1.5 0 0 1 0 5H17M7 5H4.5a1.5 1.5 0 0 0 0 5H7'),
  NavItem('Profile', '/app/profile', 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8Zm0 2c-4 0-7 2.2-7 5v1h14v-1c0-2.8-3-5-7-5Z'),
];

/// A stroked 24x24 SVG path, coloured by the surrounding icon colour.
class PathIcon extends StatelessWidget {
  const PathIcon(this.d, {super.key, this.size = 22, this.color, this.strokeWidth = 2, this.fill = false});
  final String d;
  final double size;
  final Color? color;
  final double strokeWidth;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? AppColors.ink600;
    final hex = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = fill
        ? '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path d="$d" fill="$hex"/></svg>'
        : '<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="$d" stroke="$hex" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round"/></svg>';
    return ExcludeSemantics(child: SvgPicture.string(svg, width: size, height: size));
  }
}

/// The signed-in shell: the page, the drifting backdrop behind it, and the
/// floating bottom pill. The answering screen lives outside this shell, so it
/// has neither the backdrop nor the bar.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.page,
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackdrop()),
          Positioned.fill(child: child),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UpdateReadyCard(),
          AppBottomNav(location: location),
        ],
      ),
    );
  }
}

/// Shown above the tab bar once a new version is downloaded. Lives in the
/// shell, so it never appears over a quiz.
class UpdateReadyCard extends StatelessWidget {
  const UpdateReadyCard({super.key});

  @override
  Widget build(BuildContext context) {
    final update = context.watch<AppUpdate>();
    if (!update.ready) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 512),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadii.cardBorder,
              boxShadow: AppShadows.lift,
              border: Border.all(color: AppColors.brand200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Update ready', style: AppText.display(size: 16, color: AppColors.ink900)),
                      Text('Restart to use the new version.', style: AppText.body(size: AppText.sm, color: AppColors.ink600)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                UiButton(label: 'Restart', size: UiButtonSize.md, onPressed: update.install),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.location});
  final String location;

  bool _isActive(String to) => to == '/app' ? location == '/app' : location.startsWith(to);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom > 0 ? bottom : 8),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 512),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppShadows.lift,
              border: Border.all(color: AppColors.ink200.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                for (final item in appNav)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: _NavButton(item: item, active: _isActive(item.to)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.active});
  final NavItem item;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.brand700 : AppColors.ink500;
    return Semantics(
      selected: active,
      button: true,
      label: item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (!active || GoRouterState.of(context).uri.path != item.to) context.go(item.to);
        },
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          curve: Motion.standard,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          decoration: BoxDecoration(
            // "You are here", said three ways: the fill, the darker label and
            // the pink line under it.
            color: active ? AppColors.brand100 : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Bounces as its tab opens.
              Pulse(
                trigger: active,
                when: (now) => now == true,
                peak: 1.25,
                child: PathIcon(item.icon, size: 22, color: color),
              ),
              const SizedBox(height: 2),
              ExcludeSemantics(
                // Shrinks rather than cuts: the labels on a small phone.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: AppText.body(
                      size: AppText.xs,
                      weight: active ? FontWeight.w800 : FontWeight.w700,
                      color: color,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              // Always there, so every tab is the same height; pink when on.
              AnimatedContainer(
                duration: Motion.of(context, Motion.fast),
                curve: Motion.standard,
                width: active ? 20 : 0,
                height: 3,
                decoration: BoxDecoration(color: AppColors.pink500, borderRadius: AppRadii.pillBorder),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The standard scrolling page inside the shell: the `container-page` column,
/// centred and capped on a tablet, with room at the bottom for the floating
/// nav (`pb-safe-nav`). Pull to refresh when [onRefresh] is given.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.children,
    this.onRefresh,
    this.padTop = true,
    this.bottomNav = true,
    this.controller,
    this.maxWidth = 720,
  });

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final bool padTop;
  final bool bottomNav;
  final ScrollController? controller;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final hPad = width >= 640 ? 24.0 : 16.0;
    final bottom = bottomNav ? 88 + mq.padding.bottom : 16 + mq.padding.bottom;

    Widget list = ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsets.fromLTRB(
        math.max(hPad, (width - maxWidth) / 2),
        padTop ? mq.padding.top + 8 : 0,
        math.max(hPad, (width - maxWidth) / 2),
        bottom,
      ),
      children: children,
    );

    if (onRefresh != null) {
      list = RefreshIndicator(
        color: AppColors.brand600,
        backgroundColor: AppColors.white,
        onRefresh: onRefresh!,
        edgeOffset: mq.padding.top,
        child: list,
      );
    }

    return MediaQuery.removePadding(context: context, removeBottom: true, child: list);
  }
}

/// `AppPageHeader` - an inner page's plain title bar, with an optional back
/// button (pages reached by a push) and an action slot.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({super.key, required this.title, this.subtitle, this.emoji, this.action, this.back = false});
  final String title;
  final String? subtitle;
  final String? emoji;
  final Widget? action;
  final bool back;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (back) ...[const AppBackButton(), const SizedBox(width: 8)],
          if (emoji != null) ...[
            Padding(padding: const EdgeInsets.only(top: 2), child: Emoji(emoji!, size: 30)),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: AppText.display(size: 24, color: AppColors.ink900)),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: AppText.body(size: 14, color: AppColors.ink500)),
                  ),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// A round back button that pops, or goes home when there is nothing to pop.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onDark = false, this.fallback = '/app'});
  final bool onDark;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Back',
      child: InkResponse(
        radius: 24,
        onTap: () => context.canPop() ? context.pop() : context.go(fallback),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: onDark ? AppColors.white.withValues(alpha: 0.15) : AppColors.white,
            shape: BoxShape.circle,
            boxShadow: onDark ? null : AppShadows.card,
          ),
          child: Icon(Icons.arrow_back_rounded, size: 20, color: onDark ? AppColors.white : AppColors.ink800),
        ),
      ),
    );
  }
}

/// `AppHeroHeader` - the flat brand-600 banner with two soft blooms.
class AppHeroHeader extends StatelessWidget {
  const AppHeroHeader({super.key, required this.title, this.subtitle, this.child, this.back = false});
  final String title;
  final String? subtitle;
  final Widget? child;
  final bool back;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.brand600, borderRadius: AppRadii.cardBorder, boxShadow: AppShadows.lift),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(top: -40, right: -32, child: _bloom(128)),
          Positioned(bottom: -48, left: -24, child: _bloom(112)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (back) const SizedBox(width: 40, child: AppBackButton(onDark: true)),
                    Expanded(
                      child: Semantics(
                        header: true,
                        // The web title never wraps and never truncates: the
                        // size steps down to keep it on one line.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: AppText.display(size: 18, color: AppColors.white),
                          ),
                        ),
                      ),
                    ),
                    if (back) const SizedBox(width: 40),
                  ],
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      subtitle!,
                      textAlign: TextAlign.center,
                      style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.white.withValues(alpha: 0.85)),
                    ),
                  ),
                if (child != null) Padding(padding: const EdgeInsets.only(top: 16), child: child!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bloom(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.white.withValues(alpha: 0.1), shape: BoxShape.circle),
      );
}

/// The sign-off - logo, tagline, links, legal line. Only the profile shows it.
/// A footer link: small words, a 44px place to tap.
class _FooterLink extends StatelessWidget {
  const _FooterLink(this.label, {required this.style, required this.onTap});
  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Center(widthFactor: 1, child: Text(label, style: style)),
        ),
      );
}

class AppFooter extends StatelessWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final year = DateTime.now().year;
    TextStyle link = AppText.body(size: 12, color: AppColors.white.withValues(alpha: 0.7));

    return Container(
      margin: const EdgeInsets.only(top: 40),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(color: AppColors.brand800, borderRadius: AppRadii.cardBorder),
      child: Column(
        children: [
          const UiLogo(onDark: true, size: UiLogoSize.sm),
          const SizedBox(height: 12),
          Text('Learn Today, Lead Tomorrow', style: AppText.display(size: 14, color: AppColors.accent400)),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 4,
            children: [
              _FooterLink(
                'About',
                style: link,
                onTap: () => launchUrl(Uri.parse('${AppConfig.siteUrl}/about'), mode: LaunchMode.externalApplication),
              ),
              _FooterLink('Subscription', style: link, onTap: () => context.push('/app/subscription')),
            ],
          ),
          const SizedBox(height: 12),
          Text('© $year Hywill Learning', style: AppText.body(size: AppText.xs, color: AppColors.white.withValues(alpha: 0.5))),
        ],
      ),
    );
  }
}

/// The moving background: clouds drifting across, stars twinkling, dots
/// bobbing, and a paper plane now and then. Transform and opacity only.
class AppBackdrop extends StatefulWidget {
  const AppBackdrop({super.key});

  @override
  State<AppBackdrop> createState() => _AppBackdropState();
}

class _AppBackdropState extends State<AppBackdrop> with SingleTickerProviderStateMixin {
  // An unbounded clock, like the web's independent CSS loops: every shape
  // runs on its own period, so nothing jumps when a shared cycle wraps.
  final _t = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _t.value = e.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: the shapes stay, the movement stops (and so does the clock).
    if (Motion.reduced(context)) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  static const _cloud =
      '<svg viewBox="0 0 120 50" xmlns="http://www.w3.org/2000/svg"><g fill="#FILL"><ellipse cx="60" cy="28" rx="34" ry="18"/><ellipse cx="34" cy="34" rx="22" ry="13"/><ellipse cx="86" cy="35" rx="24" ry="14"/><rect x="30" y="30" width="62" height="14" rx="7"/></g></svg>';
  static const _star = 'M12 2l2.9 6.3 6.9.9-5.1 4.7 1.3 6.8L12 17.4 6 20.7l1.3-6.8L2.2 9.2l6.9-.9L12 2Z';
  static const _plane =
      '<svg viewBox="0 0 40 40" xmlns="http://www.w3.org/2000/svg"><path d="M4 18l30-12-12 30-5-11-13-7Z" fill="#A585F5"/><path d="M17 25l5-11 12-8-17 19Z" fill="#7C4DEE"/></svg>';

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;

          return ValueListenableBuilder<double>(
            valueListenable: _t,
            builder: (context, t, _) {
              // `drift`: from its resting left edge to 100vw + 16rem.
              Widget cloud(double top, double left, double width, double opacity, String fill, double period, double delay) {
                final x = loopAt(t, period, delay) * (w + 256);
                return Positioned(
                  top: h * top,
                  left: left,
                  child: Transform.translate(
                    offset: Offset(x, 0),
                    child: Opacity(
                      opacity: opacity,
                      child: SvgPicture.string(_cloud.replaceAll('#FILL', fill), width: width),
                    ),
                  ),
                );
              }

              // `twinkle` 6s: opacity .15 -> .7, scale .8 -> 1.15, rotate 0 -> 12deg.
              Widget star(double top, double left, double size, double delay) {
                final k = pingPong(loopAt(t, 6, delay));
                return Positioned(
                  top: h * top,
                  left: w * left,
                  child: Opacity(
                    opacity: lerp(0.15, 0.7, k),
                    child: Transform.rotate(
                      angle: k * 12 * math.pi / 180,
                      child: Transform.scale(
                        scale: lerp(0.8, 1.15, k),
                        child: PathIcon(_star, size: size, color: AppColors.accent400, fill: true),
                      ),
                    ),
                  ),
                );
              }

              // `bob` 7s: up 14px, opacity .35 -> .7.
              Widget dot(double top, double left, double size, Color color, double delay) {
                final k = pingPong(loopAt(t, 7, delay));
                return Positioned(
                  top: h * top,
                  left: w * left,
                  child: Transform.translate(
                    offset: Offset(0, -14 * k),
                    child: Opacity(
                      opacity: lerp(0.35, 0.7, k),
                      child: Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                );
              }

              // `fly` 34s linear: in by 6%, mid-screen and highest at 40%,
              // gone by 70%, then off-screen for the rest - occasional.
              Widget plane() {
                final p = loopAt(t, 34, 0);
                double x, y, deg, o;
                if (p < 0.4) {
                  final k = p / 0.4;
                  x = lerp(-96, w / 2, k);
                  y = lerp(0, -48, k);
                  deg = lerp(-8, 4, k);
                } else if (p < 0.7) {
                  final k = (p - 0.4) / 0.3;
                  x = lerp(w / 2, w + 96, k);
                  y = lerp(-48, -16, k);
                  deg = lerp(4, -4, k);
                } else {
                  x = w + 96;
                  y = -16;
                  deg = -4;
                }
                if (p < 0.06) {
                  o = lerp(0, 0.7, p / 0.06);
                } else if (p < 0.4) {
                  o = 0.7;
                } else if (p < 0.7) {
                  o = lerp(0.7, 0, (p - 0.4) / 0.3);
                } else {
                  o = 0;
                }
                return Positioned(
                  top: h * 0.22,
                  left: 0,
                  child: Transform.translate(
                    offset: Offset(x, y),
                    child: Transform.rotate(
                      angle: deg * math.pi / 180,
                      child: Opacity(opacity: o, child: SvgPicture.string(_plane, width: 32)),
                    ),
                  ),
                );
              }

              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // Three depths, three speeds; the slowest is the largest.
                  cloud(0.08, -96, 160, 0.6, '#EDE7FE', 68, 0),
                  cloud(0.34, -128, 224, 0.45, '#EDE7FE', 96, -30),
                  cloud(0.68, -80, 128, 0.4, '#FFE0EE', 52, -18),
                  star(0.14, 0.82, 16, 0),
                  star(0.46, 0.09, 12, 1.6),
                  star(0.61, 0.88, 20, 3.1),
                  star(0.86, 0.22, 12, 2.2),
                  star(0.30, 0.58, 10, 4.4),
                  dot(0.20, 0.30, 10, AppColors.brand200, 0),
                  dot(0.38, 0.76, 8, AppColors.pink200, 1.2),
                  dot(0.55, 0.18, 12, AppColors.accent300, 2.4),
                  dot(0.72, 0.64, 8, AppColors.brand200, 0.8),
                  dot(0.90, 0.84, 10, AppColors.pink200, 3.2),
                  dot(0.08, 0.48, 8, AppColors.brand200, 2),
                  plane(),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}

/// Remounts its child whenever the acting student changes, so every screen
/// refetches for the child you just switched to (the web app keys `<main>` on
/// the student id). Without it you would see a sibling's points under the new
/// name.
class StudentScoped extends StatelessWidget {
  const StudentScoped({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final id = context.select<AuthStore, int?>((a) => a.student?.id);
    final gen = context.select<AuthStore, int>((a) => a.generation);
    return KeyedSubtree(key: ValueKey('student-$id-$gen'), child: child);
  }
}
