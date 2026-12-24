import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'models/models.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/auth/whatsapp_sign_in_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/journey/journey_screen.dart';
import 'screens/leaderboards/leaderboards_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/play/play_screen.dart';
import 'screens/practice/practice_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/progress/progress_screen.dart';
import 'screens/quizzes/quiz_set_screen.dart';
import 'screens/quizzes/quiz_type_screen.dart';
import 'screens/quizzes/quizzes_screen.dart';
import 'screens/rewards/rewards_screen.dart';
import 'screens/subscription/subscription_screen.dart';
import 'screens/support/support_list_screen.dart';
import 'screens/support/support_new_screen.dart';
import 'screens/support/support_thread_screen.dart';
import 'screens/timed/timed_screen.dart';
import 'screens/tutorial/tutorial_screen.dart';
import 'services/features.dart';
import 'state/auth_store.dart';
import 'theme/motion.dart';
import 'widgets/app/app_shell.dart';
import 'widgets/profile/profile_completion_gate.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

/// Pages that need a plan feature before they load - the web app's
/// `definePageMeta({ feature })`. `/app/play` is read from its query instead.
const _pageFeatures = <String, String>{
  '/app/journey': Feature.journey,
  '/app/leaderboards': Feature.leaderboards,
  '/app/progress': Feature.progressStats,
  '/app/rewards': Feature.badges,
  '/app/timed': Feature.timedQuiz,
};

/// The five tabs swap without an animation; everything else slides in the
/// platform's own way.
const _tabs = {'/app', '/app/quizzes', '/app/journey', '/app/leaderboards', '/app/profile'};

/// Whether a path is one of the five tabs, which are switched to, not pushed.
bool isTab(String path) => _tabs.contains(path);

/// A link without the website's address in front: the part that names a screen.
String pathOf(Uri uri) => uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;

/// Opens an in-app path that came from outside - a notification or a link -
/// over whatever the child has on screen.
void openFromOutside(GoRouter router, String path) {
  final here = router.state.uri;
  if (pathOf(here) == path) return;

  final to = Uri.parse(path).path;
  if (isTab(to)) {
    router.go(path);
  } else if (to == '/app/play' && here.path == to) {
    // One quiz at a time: a timed one must not run on underneath.
    router.pushReplacement(path);
  } else {
    // Pushed, so back returns to where they were, and a second quiz set does
    // not keep showing the first.
    router.push(path);
  }
}

/// Whether a sheet about the app itself can open now: the app is in front, with
/// no pop-up open or about to be. [canInterruptForUpdate] judges the page.
bool screenIsClear(GoRouter router) {
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return false;

  // The home screen is about to open a certificate.
  if (router.state.uri.queryParameters.containsKey('certificate')) return false;

  // Every pop-up opens on the root navigator, above the pages.
  Route<dynamic>? top;
  rootNavigatorKey.currentState?.popUntil((route) {
    top = route;
    return true;
  });
  return top?.settings is Page;
}

GoRouter buildRouter(AuthStore auth) {
  final features = Features(auth);

  Page<void> page(BuildContext context, GoRouterState state, Widget child) {
    final scoped = StudentScoped(child: child);
    if (_tabs.contains(state.uri.path)) {
      return CustomTransitionPage(
        key: state.pageKey,
        child: scoped,
        // A short fade rather than a cut; nothing under reduced motion.
        transitionDuration: Motion.of(context, Motion.fast),
        reverseTransitionDuration: Duration.zero,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation.drive(CurveTween(curve: Motion.out)), child: child),
      );
    }
    return MaterialPage(key: state.pageKey, child: scoped);
  }

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: auth.isSignedIn ? '/app' : '/auth/login',
    refreshListenable: auth,
    debugLogDiagnostics: false,

    // The web app's `auth` + `plan.global` middleware in one place.
    redirect: (context, state) async {
      final path = state.uri.path;

      if (path == '/' || path.isEmpty) return auth.isSignedIn ? '/app' : '/auth/login';

      final inApp = path.startsWith('/app');
      final onEntry = path == '/auth/login' || path == '/auth/register';

      if (inApp && !auth.isSignedIn) {
        // Remember where they were heading, and send them back after log-in.
        return Uri(path: '/auth/login', queryParameters: {'next': pathOf(state.uri)}).toString();
      }

      if (onEntry && auth.isSignedIn) return '/app';

      if (!inApp) return null;

      // Only a screen that needs a feature waits, and only for the refresh
      // the app starts with - a family that just paid must be judged by the
      // account as it is now, not as it was cached.
      final declared = _pageFeatures[path];
      final needed = path == '/app/play'
          ? Features.forPlay(state.uri.queryParameters)
          : (declared != null ? [declared] : const <String>[]);

      if (needed.isEmpty) return null;

      await auth.settled();
      final locked = features.firstLocked(needed);

      return locked == null ? null : Features.unlockPath(locked);
    },

    routes: [
      GoRoute(path: '/', redirect: (_, _) => auth.isSignedIn ? '/app' : '/auth/login'),

      // Sign-in screens - the first thing the app shows. No public site.
      GoRoute(
        path: '/auth/login',
        pageBuilder: (c, s) => NoTransitionPage(
          key: s.pageKey,
          child: LoginScreen(
            next: s.uri.queryParameters['next'],
            linkExpired: s.uri.queryParameters['link'] == 'expired',
          ),
        ),
      ),
      GoRoute(path: '/auth/register', builder: (c, s) => const RegisterScreen()),
      GoRoute(path: '/auth/forgot-password', builder: (c, s) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/auth/reset-password',
        builder: (c, s) => ResetPasswordScreen(
          // A second link opened over the first is a new proof, so a new form.
          key: ValueKey(s.uri.queryParameters['verification']),
          login: s.uri.queryParameters['login'],
          verification: s.uri.queryParameters['verification'],
          fromWhatsapp: s.uri.queryParameters['via'] == 'whatsapp',
        ),
      ),
      GoRoute(
        path: '/auth/whatsapp',
        // No transition: it may hand straight back to /app, and the shell must
        // not still be animating out when it does.
        pageBuilder: (c, s) => NoTransitionPage(
          key: s.pageKey,
          child: WhatsappSignInScreen(
            key: ValueKey(s.uri.queryParameters['r']),
            reference: s.uri.queryParameters['r'],
            next: s.uri.queryParameters['next'],
          ),
        ),
      ),

      // Answering lives outside the shell: no bottom bar, no drifting backdrop.
      GoRoute(
        path: '/app/play',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => MaterialPage(
          key: s.pageKey,
          fullscreenDialog: false,
          // Above the shell, so it has its own gate: a PROFILE_INCOMPLETE from the
          // feed must open the sheet here, not behind this screen.
          child: ProfileCompletionGate(
            refreshOnMount: false,
            child: StudentScoped(child: PlayScreen(query: s.uri.queryParameters)),
          ),
        ),
      ),

      // The help desk's writing screens are outside the shell too: a chat
      // needs its composer at the bottom, where the tab bar would be.
      GoRoute(
        path: '/app/help/new',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => MaterialPage(
          key: s.pageKey,
          child: StudentScoped(child: SupportNewScreen(query: s.uri.queryParameters)),
        ),
      ),
      GoRoute(
        path: '/app/help/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => MaterialPage(
          key: s.pageKey,
          child: StudentScoped(child: SupportThreadScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0)),
        ),
      ),

      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        // An older account missing sign-up's newer details is stopped here.
        builder: (context, state, child) => ProfileCompletionGate(child: AppShell(location: state.uri.path, child: child)),
        routes: [
          GoRoute(path: '/app', pageBuilder: (c, s) => page(c, s, HomeScreen(openCertificate: s.uri.queryParameters['certificate'] == '1'))),
          GoRoute(path: '/app/quizzes', pageBuilder: (c, s) => page(c, s, const QuizzesScreen())),
          GoRoute(
            path: '/app/quizzes/type/:type',
            pageBuilder: (c, s) => page(c, s, QuizTypeScreen(type: s.pathParameters['type'] ?? 'quiz')),
          ),
          GoRoute(
            path: '/app/quizzes/:id',
            pageBuilder: (c, s) => page(c, s, QuizSetScreen(id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0)),
          ),
          // Old links to curated sets.
          GoRoute(path: '/app/groups', redirect: (_, _) => '/app/quizzes'),
          GoRoute(path: '/app/groups/:id', redirect: (_, s) => '/app/quizzes/${s.pathParameters['id']}'),
          GoRoute(path: '/app/journey', pageBuilder: (c, s) => page(c, s, const JourneyScreen())),
          GoRoute(
            path: '/app/leaderboards',
            pageBuilder: (c, s) => page(c, s, LeaderboardsScreen(query: s.uri.queryParameters)),
          ),
          GoRoute(path: '/app/timed', pageBuilder: (c, s) => page(c, s, const TimedScreen())),
          GoRoute(path: '/app/tutorial', pageBuilder: (c, s) => page(c, s, const TutorialScreen())),
          GoRoute(path: '/app/profile', pageBuilder: (c, s) => page(c, s, const ProfileScreen())),
          GoRoute(path: '/app/progress', pageBuilder: (c, s) => page(c, s, const ProgressScreen())),
          GoRoute(path: '/app/rewards', pageBuilder: (c, s) => page(c, s, const RewardsScreen())),
          GoRoute(path: '/app/notifications', pageBuilder: (c, s) => page(c, s, const NotificationsScreen())),
          GoRoute(
            path: '/app/subscription',
            pageBuilder: (c, s) => page(
              c,
              s,
              SubscriptionScreen(
                unlock: s.uri.queryParameters['unlock'],
                studentId: int.tryParse(s.uri.queryParameters['student'] ?? ''),
              ),
            ),
          ),
          GoRoute(path: '/app/practice', pageBuilder: (c, s) => page(c, s, const PracticeScreen())),
          GoRoute(path: '/app/help', pageBuilder: (c, s) => page(c, s, const SupportListScreen())),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: TextButton(onPressed: () => context.go('/app'), child: const Text('Go home')),
      ),
    ),
  );
}

/// Opens an in-app path the way the web app's `<NuxtLink>` would: tabs are
/// switched to, everything else is pushed so the back button returns.
void openPath(BuildContext context, String to) {
  final uri = Uri.parse(to);
  if (_tabs.contains(uri.path)) {
    context.go(to);
  } else {
    context.push(to);
  }
}

/// [openPath], but resolves when the pushed page is closed - for a list that
/// should reload once the child comes back to it.
Future<void> openPathAwait(BuildContext context, String to) async {
  final uri = Uri.parse(to);
  if (_tabs.contains(uri.path)) {
    context.go(to);
    return;
  }
  await context.push<void>(to);
}
