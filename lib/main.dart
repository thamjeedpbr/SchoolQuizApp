import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'router.dart';
import 'services/app_update.dart';
import 'services/catalog.dart';
import 'services/device_headers.dart';
import 'services/features.dart';
import 'services/notification_target.dart';
import 'services/push_client.dart';
import 'services/push_service.dart';
import 'services/screenshot_guard.dart';
import 'services/sound.dart';
import 'state/auth_store.dart';
import 'theme/tokens.dart';
import 'widgets/subscription/subscription_required_prompt.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final prefs = await SharedPreferences.getInstance();
  final auth = AuthStore(prefs)..restore();

  late final AuthService authService;
  final api = ApiClient(
    tokenProvider: () => auth.token,
    deviceHeaders: readDeviceHeaders(),
    onUnauthenticated: auth.clear,
    onFeatureLocked: () => authService.refreshAccount().ignore(),
    // Opens the "Complete your profile" sheet, then confirms against auth/me.
    onProfileIncomplete: (missing) {
      List<String>? list(Object? v) => v is List ? v.map((e) => '$e').toList() : null;
      auth.applyProfileMissing(account: list(missing?['account']), student: list(missing?['student']));
      authService.refreshAccount().ignore();
    },
    // A lapsed family past the free daily quiz: "See plans", once. The plan
    // may also have just run out, so the cached account is re-read too.
    onSubscriptionRequired: () {
      if (SubscriptionRequiredPrompt.show()) authService.refreshAccount().ignore();
    },
  );
  authService = AuthService(api, auth);

  // The cached account renders immediately; then it is re-read in the
  // background so a stale cache - a child added on another device, a plan
  // bought on the website - corrects itself without anyone waiting for it.
  if (auth.isSignedIn) {
    auth.trackRefresh(authService.refreshAccount().then((_) {}, onError: (_) {}));
  }

  runApp(HywillApp(auth: auth, api: api, authService: authService, sound: Sound(prefs), prefs: prefs));
}

class HywillApp extends StatefulWidget {
  const HywillApp({
    super.key,
    required this.auth,
    required this.api,
    required this.authService,
    required this.sound,
    required this.prefs,
  });

  final AuthStore auth;
  final ApiClient api;
  final AuthService authService;
  final Sound sound;
  final SharedPreferences prefs;

  @override
  State<HywillApp> createState() => _HywillAppState();
}

/// A hywill.in link tapped while the app is running.
///
/// "Open app" on our WhatsApp "verified" reply links to `/app` (once the bare
/// site). Coming to the front is all it means: going there would throw away the
/// sign-up the family is in the middle of. A link that asks for something
/// (`/app?certificate=1`, a quiz set) opens over what is on screen, as a
/// notification does. Signing in and resetting are left to the router, as is a
/// family that is signed out: it logs in first.
///
/// Observers are asked in the order they were added, so this one has to be
/// added before the router's own.
class AppLinkObserver with WidgetsBindingObserver {
  AppLinkObserver(this.router, this.auth);

  final GoRouter router;
  final AuthStore auth;

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    final uri = routeInformation.uri;
    if (uri.path.isEmpty || uri.path == '/' || (uri.path == '/app' && !uri.hasQuery)) return true;
    if (!uri.path.startsWith('/app') || !auth.isSignedIn) return false;

    openFromOutside(router, pathOf(uri));
    return true;
  }
}

class _HywillAppState extends State<HywillApp> {
  late final GoRouter _router = buildRouter(widget.auth);
  late final _links = AppLinkObserver(_router, widget.auth);
  late final AppUpdate _update = AppUpdate(
    widget.prefs,
    canInterrupt: () => canInterruptForUpdate(_router.state.uri.path),
  );

  late final _screenshots = ScreenshotGuard(widget.prefs, widget.api, _router);

  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final PushService _push = PushService(widget.prefs, widget.api, widget.auth, FirebasePushClient())
    ..banner = _showPush
    ..open = (target) => _opener.open(target).ignore();

  late final NotificationOpener _opener = NotificationOpener(
    router: _router,
    auth: widget.auth,
    service: widget.authService,
    say: (text) => _messenger.currentState?.showSnackBar(SnackBar(content: Text(text))),
  );

  /// Android shows nothing itself for a push that lands with the app open. Not
  /// over a question or a half-written message: it is in the inbox either way.
  void _showPush(PushText text) {
    if (!canInterruptForUpdate(_router.state.uri.path)) return;
    _messenger.currentState?.showSnackBar(SnackBar(
      content: Text([text.title, text.body].where((t) => t.isNotEmpty).join('\n')),
      action: SnackBarAction(label: 'Open', onPressed: () => _push.tapped(text.target)),
    ));
  }

  /// Re-reads the account when the family comes back to the app, at most once
  /// a minute. A plan ends at an exact moment, usually while the app sits in
  /// the background, and one bought on the website should drop its padlocks
  /// without a restart. The router listens to the store, so a screen whose
  /// feature is gone moves to the plans page on its own.
  late final AppLifecycleListener _planOnResume = AppLifecycleListener(onResume: () {
    _push.resumed().ignore();
    if (!widget.auth.isSignedIn) return;
    final now = DateTime.now();
    if (now.difference(_lastPlanRead) < const Duration(minutes: 1)) return;
    _lastPlanRead = now;
    widget.auth.trackRefresh(widget.authService.refreshAccount().then((_) {}, onError: (_) {}));
  });
  DateTime _lastPlanRead = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_links);
    _update.start();
    _screenshots.start();
    widget.authService.onSigningOut = _push.unregister;
    // After the first frame, so a tapped notification has a router to open in.
    WidgetsBinding.instance.addPostFrameCallback((_) => _push.start().ignore());
    _planOnResume;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_links);
    _planOnResume.dispose();
    _update.dispose();
    _screenshots.dispose();
    _push.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.auth),
        ChangeNotifierProvider.value(value: widget.sound),
        ChangeNotifierProvider.value(value: _update),
        ChangeNotifierProvider.value(value: _push),
        Provider.value(value: widget.api),
        Provider.value(value: widget.authService),
        Provider.value(value: widget.prefs),
        Provider.value(value: _opener),
        Provider(create: (_) => Catalog(widget.api)),
        ProxyProvider<AuthStore, Features>(update: (_, auth, _) => Features(auth)),
      ],
      child: MaterialApp.router(
        title: 'Hywill',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        routerConfig: _router,
        scaffoldMessengerKey: _messenger,
        builder: (context, child) {
          // A children's app: honour a moderate system font increase, but never
          // let a huge one break a layout.
          final mq = MediaQuery.of(context);
          final scale = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.25);
          return MediaQuery(data: mq.copyWith(textScaler: scale), child: child ?? const SizedBox());
        },
      ),
    );
  }
}
