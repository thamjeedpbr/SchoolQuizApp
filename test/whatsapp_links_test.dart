import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/main.dart' show AppLinkObserver;
import 'package:hywill/router.dart';
import 'package:hywill/screens/auth/whatsapp_sign_in_screen.dart';
import 'package:hywill/screens/quizzes/quiz_set_screen.dart';
import 'package:hywill/services/app_update.dart';
import 'package:hywill/services/catalog.dart';
import 'package:hywill/services/features.dart';
import 'package:hywill/services/push_client.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/dashboard/topper_certificate.dart';

const _anu = {'id': 1, 'name': 'ANU', 'medium_preference': 'ml'};
const _binu = {'id': 2, 'name': 'BINU', 'medium_preference': 'ml'};
const _account = {
  'id': 1,
  'name': 'RAJAN',
  'phone': '9847012345',
  'students': [_anu, _binu],
};

class _FakeApi extends ApiClient {
  _FakeApi() : super(tokenProvider: () => 't');

  final posts = <String>[];

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async => switch (path) {
        'auth/me' => _account,
        'plans' || 'subscriptions' || 'banners' => <dynamic>[],
        'auth/phone-method' => {'method': 'off'},
        'me/top-ranks' => {
            'titles': [
              {'scope': 'state', 'period': 'all_time', 'rank': 2, 'out_of': 120},
            ],
          },
        _ => null,
      };

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    posts.add(path);
    switch (path) {
      case 'auth/phone/login':
        if ((body! as Map)['reference'] != 'good') throw ApiError('PHONE_NOT_VERIFIED', 'No', 422);
        return {'token': 't', 'user': _account, 'student': _anu};
      case 'students/2/token':
        return {'token': 't2', 'student': _binu};
      case 'auth/reset-password':
        throw ApiError('INVALID_RESET_CODE', 'No', 422);
    }
    throw StateError('unexpected POST $path');
  }
}

/// The real router, opened by a link.
Future<(GoRouter, AuthStore, _FakeApi)> _open(WidgetTester tester, String link) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'sq.guide_seen': true});
  final prefs = await SharedPreferences.getInstance();
  final store = AuthStore(prefs);
  final api = _FakeApi();
  final router = buildRouter(store);

  // Before the router's own, as in the app.
  final links = AppLinkObserver(router, store);
  WidgetsBinding.instance.addObserver(links);
  addTearDown(() => WidgetsBinding.instance.removeObserver(links));

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider(create: (_) => Sound(prefs)),
        Provider<ApiClient>.value(value: api),
        Provider.value(value: AuthService(api, store)),
        Provider.value(value: prefs),
        ChangeNotifierProvider(create: (_) => AppUpdate(prefs, canInterrupt: () => false)),
        ChangeNotifierProvider(create: (_) => PushService(prefs, api, store, FirebasePushClient())),
        Provider(create: (_) => Catalog(api)),
        ProxyProvider<AuthStore, Features>(update: (_, auth, _) => Features(auth)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await _settle(tester);
  await _push(tester, link);
  return (router, store, api);
}

/// Not pumpAndSettle: the app's backdrop never stops moving.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A link tapped while the app is running, as Android hands it over.
Future<void> _push(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(MethodCall('pushRouteInformation', {'location': link})),
    (_) {},
  );
  await _settle(tester);
}

void main() {
  test('a sign-in link only ever leads inside the app', () {
    expect(safeNext('/app'), '/app');
    expect(safeNext('/app/subscription?student=2'), '/app/subscription?student=2');
    expect(safeNext('/app?certificate=1'), '/app?certificate=1');
    for (final bad in [null, '', '/apple', '/auth/login', 'https://evil.test/app', '//evil.test']) {
      expect(safeNext(bad), '/app', reason: '$bad');
    }
  });

  testWidgets('a Subscribe link signs in and opens the plans of the child it names', (tester) async {
    final (router, store, api) = await _open(
      tester,
      'https://hywill.in/auth/whatsapp?r=good&next=%2Fapp%2Fsubscription%3Fstudent%3D2',
    );

    expect(api.posts, ['auth/phone/login', 'students/2/token']);
    expect(store.student?.id, 2);
    // Dropped, or choosing a sibling next would be switched straight back.
    expect(router.state.uri.toString(), '/app/subscription');
  });

  testWidgets('a certificate link opens the certificate, once', (tester) async {
    final (router, _, _) =
        await _open(tester, 'https://hywill.in/auth/whatsapp?r=good&next=%2Fapp%3Fcertificate%3D1');

    expect(router.state.uri.toString(), '/app');
    expect(find.byType(TopperCertificateSheet), findsOneWidget);

    Navigator.of(tester.element(find.byType(TopperCertificateSheet))).pop();
    await _settle(tester);
    // A pull to refresh reads the ranks again; the certificate stays closed.
    unawaited(tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator).first).show());
    await _settle(tester);
    expect(find.byType(TopperCertificateSheet), findsNothing);
  });

  testWidgets('a used or expired link goes to log-in, and signs nobody in', (tester) async {
    final (router, store, _) = await _open(tester, 'https://hywill.in/auth/whatsapp?r=old');

    expect(router.state.uri.path, '/auth/login');
    expect(find.text('That link no longer works'), findsOneWidget);
    expect(store.isSignedIn, isFalse);

    // A new link over the failed one is tried afresh.
    await _push(tester, 'https://hywill.in/auth/whatsapp?r=good');
    expect(store.isSignedIn, isTrue);
    expect(router.state.uri.toString(), '/app');
  });

  testWidgets('a used link tapped again while signed in just opens the app', (tester) async {
    final (router, store, _) = await _open(tester, 'https://hywill.in/auth/whatsapp?r=good');

    await _push(tester, 'https://hywill.in/auth/whatsapp?r=old');
    expect(store.isSignedIn, isTrue);
    expect(router.state.uri.toString(), '/app');
  });

  testWidgets('sign-in waits for the launch refresh, which carries the old token', (tester) async {
    final (_, store, api) = await _open(tester, 'https://hywill.in/auth/login');
    store.trackRefresh(Future<void>.delayed(const Duration(seconds: 5)));

    await _push(tester, 'https://hywill.in/auth/whatsapp?r=good');
    expect(api.posts, isEmpty);

    await tester.pump(const Duration(seconds: 5));
    await _settle(tester);
    expect(store.isSignedIn, isTrue);
  });

  testWidgets('an expired reset link from WhatsApp goes to log-in', (tester) async {
    await _open(tester, 'https://hywill.in/auth/reset-password?login=9847012345&verification=v&via=whatsapp');

    expect(find.text('Six-digit code'), findsNothing);
    await tester.tap(find.text('Change my password'));
    await _settle(tester);
    expect(find.text('That link no longer works'), findsOneWidget);
  });

  testWidgets('"Open app" leaves a half-filled sign-up where it is', (tester) async {
    final (router, _, _) = await _open(tester, 'https://hywill.in/auth/register');
    expect(router.state.uri.path, '/auth/register');

    for (final link in ['https://hywill.in/app', 'https://hywill.in/']) {
      await _push(tester, link);
      expect(router.state.uri.path, '/auth/register', reason: link);
    }
  });

  testWidgets('a page link opens that page over the current one, and back returns', (tester) async {
    final (router, _, _) = await _open(tester, 'https://hywill.in/auth/whatsapp?r=good');

    await _push(tester, 'https://hywill.in/app/quizzes/5');
    expect(pathOf(router.state.uri), '/app/quizzes/5');
    // A second set is a new screen, not the first one under a new address.
    await _push(tester, 'https://hywill.in/app/quizzes/6');
    expect(tester.widget<QuizSetScreen>(find.byType(QuizSetScreen)).id, 6);

    router.pop();
    await _settle(tester);
    expect(pathOf(router.state.uri), '/app/quizzes/5');
    expect(tester.widget<QuizSetScreen>(find.byType(QuizSetScreen)).id, 5);
  });

  testWidgets('a page link opened signed out is remembered for after log-in', (tester) async {
    final (router, _, _) = await _open(tester, 'https://hywill.in/app/leaderboards?period=weekly');

    expect(router.state.uri.path, '/auth/login');
    expect(router.state.uri.queryParameters['next'], '/app/leaderboards?period=weekly');
  });

  test('every page Android hands to the app has a screen, and the website keeps its own', () async {
    SharedPreferences.setMockInitialValues({});
    final router = buildRouter(AuthStore(await SharedPreferences.getInstance()));
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final exact = RegExp('android:path="([^"]+)"').allMatches(manifest).map((m) => m[1]!).toList();
    final prefixes = RegExp('android:pathPrefix="([^"]+)"').allMatches(manifest).map((m) => m[1]!).toList();

    expect(exact, containsAll(['/', '/app', '/app/quizzes', '/app/play', '/app/leaderboards']));
    for (final path in [...exact, for (final p in prefixes) '${p}5']) {
      expect(router.configuration.findMatch(Uri.parse(path)).isError, isFalse, reason: path);
    }

    // The app opens these on the site itself; claiming one would loop.
    for (final path in ['/app/subscription', '/about', '/privacy', '/delete-account']) {
      expect(exact.contains(path) || prefixes.any(path.startsWith), isFalse, reason: path);
    }
  });
}
