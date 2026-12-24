import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart' show rootNavigatorKey;
import 'package:hywill/services/notification_target.dart';
import 'package:hywill/services/push_client.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/app/push_card.dart';
import 'package:hywill/widgets/app/push_sheet.dart';
import 'package:hywill/widgets/ui/ui.dart';

class FakeClient implements PushClient {
  bool configured = true;
  bool allowed = false;

  /// What the family answers when Android asks.
  bool answer = true;
  NotificationTarget? launchedByTap;
  int tokens = 0;
  int asked = 0;
  int settingsOpened = 0;
  String? live;

  /// Android's question stays on the screen until this completes.
  Completer<void>? answering;

  final token = StreamController<String>.broadcast(sync: true);
  final foreground = StreamController<void>.broadcast(sync: true);
  final tap = StreamController<NotificationTarget>.broadcast(sync: true);

  @override
  Future<bool> init() async => configured;
  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> askPermission() async {
    asked++;
    await answering?.future;
    return allowed = answer;
  }

  @override
  Future<String?> getToken() async => live ??= 'token-${++tokens}';
  @override
  Future<void> deleteToken() async => live = null;
  @override
  Future<void> openSettings() async => settingsOpened++;
  @override
  Stream<String> get onToken => token.stream;
  @override
  Stream<void> get onForeground => foreground.stream;
  @override
  Stream<NotificationTarget> get onTap => tap.stream;
  @override
  Future<NotificationTarget?> openedByTap() async => launchedByTap;
}

class _FakeApi extends ApiClient {
  _FakeApi() : super(tokenProvider: () => 't');

  final calls = <String>[];
  bool offline = false;

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async => _record('POST', path, body);

  @override
  Future<dynamic> del(String path, {Object? body}) async => _record('DELETE', path, body);

  void _record(String method, String path, Object? body) {
    if (offline) throw ApiError('NETWORK_ERROR', 'offline', 0);
    calls.add([method, path, if (body is Map) body['token']].join(' '));
  }
}

void main() {
  late FakeClient client;
  late SharedPreferences prefs;
  late AuthStore auth;
  late AuthService service;
  late PushService push;
  late _FakeApi api;

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

  void signIn() => auth.setSession(token: 't', user: Account.fromJson({'id': 1, 'name': 'Parent'}));

  Future<void> setUpWith({Map<String, Object> saved = const {}, bool signedIn = true}) async {
    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    auth = AuthStore(prefs);
    if (signedIn) signIn();
    api = _FakeApi();
    service = AuthService(api, auth);
    push = PushService(prefs, api, auth, client);
    service.onSigningOut = push.unregister;
  }

  setUp(() => client = FakeClient());

  test('a build without Firebase never offers push', () async {
    client.configured = false;
    await setUpWith();
    await push.start();
    expect(push.status, PushStatus.unavailable);
  });

  int inDays(int days) => DateTime.now().add(Duration(days: days)).millisecondsSinceEpoch;

  test('the first launch asks, before anybody signs in, and signing in registers', () async {
    await setUpWith(signedIn: false);
    await push.start();
    await settle();
    expect(client.asked, 1);
    expect(push.status, PushStatus.on);
    expect(api.calls, isEmpty);
    expect(client.tokens, 0);

    signIn();
    await settle();
    expect(api.calls, ['POST devices token-1']);
  });

  test('somebody already signed in is registered as soon as they allow it, once', () async {
    client.answering = Completer();
    await setUpWith();
    await push.start();
    await settle();
    expect(api.calls, isEmpty);

    client.answering!.complete();
    await settle();
    // Android's question closing also brings the app back to the front.
    await push.resumed();
    expect(api.calls, ['POST devices token-1']);
  });

  test('a phone that allows it already is not asked', () async {
    client.allowed = true;
    await setUpWith();
    await push.start();
    await settle();
    expect(client.asked, 0);
    expect(api.calls, ['POST devices token-1']);
  });

  test('a refusal is asked about once more, a week later, and never again', () async {
    client.answer = false;
    await setUpWith();
    await push.start();
    await settle();
    expect(push.status, PushStatus.blocked);
    expect(prefs.getInt(PushService.askAgainKey), inInclusiveRange(inDays(6), inDays(7)));

    for (final (at, asked) in [(inDays(1), 0), (inDays(-1), 1), (0, 0)]) {
      client.asked = 0;
      await setUpWith(saved: {PushService.refusedKey: true, PushService.askAgainKey: at});
      await push.start();
      await settle();
      expect(client.asked, asked, reason: '$at');
      if (asked == 1) expect(prefs.getInt(PushService.askAgainKey), 0);
    }
  });

  test('a family that turned it off when there was a switch stays off', () async {
    client.allowed = true;
    await setUpWith(saved: {PushService.choiceKey: 'off'});
    await push.start();
    await settle();
    expect(push.status, PushStatus.off);
    expect(client.asked, 0);
    expect(api.calls, isEmpty);

    await push.enable();
    expect(push.status, PushStatus.on);
    expect(api.calls, ['POST devices token-1']);
  });

  test("turned off in the phone's settings, the server forgets the phone", () async {
    await setUpWith(saved: {PushService.choiceKey: 'on', PushService.askAgainKey: 0});
    client.live = 'old';
    await push.start();
    await settle();
    expect(api.calls, ['DELETE devices old']);
    expect(client.live, isNull);
    expect(prefs.getString(PushService.choiceKey), isNull);
  });

  test('every launch registers again, and so does a new token', () async {
    client.allowed = true;
    await setUpWith(saved: {PushService.choiceKey: 'on'});
    await push.start();
    await settle();
    expect(api.calls, ['POST devices token-1']);

    client.token.add('rotated');
    await settle();
    expect(api.calls.last, 'POST devices rotated');
  });

  test("allowing it later in the phone's settings turns it on", () async {
    client.answer = false;
    await setUpWith();
    await push.start();
    await settle();
    expect(push.status, PushStatus.blocked);
    expect(api.calls, isEmpty);

    client.allowed = true;
    await push.resumed();
    expect(push.status, PushStatus.on);
    expect(api.calls, ['POST devices token-1']);
  });

  test('a registration that failed is tried again when the app comes back', () async {
    await setUpWith();
    api.offline = true;
    await push.start();
    await settle();
    expect(api.calls, isEmpty);

    api.offline = false;
    await push.resumed();
    expect(api.calls, ['POST devices token-1']);
  });

  test('signing out unregisters before the session is revoked', () async {
    client.allowed = true;
    await setUpWith(saved: {PushService.choiceKey: 'on'});
    await push.start();
    await settle();
    await service.logout();
    await settle();
    expect(api.calls, ['POST devices token-1', 'DELETE devices token-1', 'POST auth/logout']);
    expect(client.live, isNull);
  });

  test('a session that just ends also stops this phone', () async {
    client.allowed = true;
    await setUpWith(saved: {PushService.choiceKey: 'on'});
    await push.start();
    await settle();
    auth.clear();
    await settle();
    expect(client.live, isNull);
  });

  test('signing straight back in keeps the new token', () async {
    client.allowed = true;
    await setUpWith(saved: {PushService.choiceKey: 'on'});
    await push.start();
    await settle();
    auth.clear();
    signIn();
    await settle();
    expect(client.live, 'token-2');
    expect(api.calls.last, 'POST devices token-2');
  });

  test('a push with the app open refreshes the bell and the inbox', () async {
    await setUpWith();
    await push.start();
    client.foreground.add(null);
    expect(push.received.value, 1);
  });

  test('a tap opens its destination, whether or not the app was running', () async {
    client.launchedByTap = const NotificationTarget(destination: 'daily_quiz', notificationId: 'n1');
    await setUpWith();
    final opened = <String>[];
    push.open = (t) => opened.add(t.path);
    await push.start();
    expect(opened, ['/app/play?daily=1']);
    client.tap.add(const NotificationTarget(destination: 'leaderboards'));
    expect(opened.last, '/app/leaderboards');

    // Opening it is reading it, and the bell hears about that.
    await settle();
    expect(api.calls, contains('POST notifications/n1/read'));
    expect(push.received.value, 3);
  });

  test('a tap while signed out opens nothing', () async {
    client.launchedByTap = const NotificationTarget(destination: 'daily_quiz');
    await setUpWith(signedIn: false);
    var opened = 0;
    push.open = (_) => opened++;
    await push.start();
    expect(opened, 0);
  });

  group('the card', () {
    Future<void> show(WidgetTester tester, {bool manage = false}) async {
      await push.start();
      await tester.pumpWidget(MultiProvider(
        providers: [Provider.value(value: prefs), ChangeNotifierProvider.value(value: push)],
        child: MaterialApp(home: Scaffold(body: PushCard(manage: manage))),
      ));
      await tester.pump();
    }

    testWidgets('once they are on the profile only says so: there is no way to turn them off', (tester) async {
      client.allowed = true;
      await setUpWith();
      await show(tester, manage: true);
      expect(find.text('Notifications are on'), findsOneWidget);
      expect(find.byType(UiButton), findsNothing);
      await show(tester);
      expect(find.text('Notifications are on'), findsNothing);
    });

    testWidgets('turns them back on for a family that had them off', (tester) async {
      client.allowed = true;
      await setUpWith(saved: {PushService.choiceKey: 'off'});
      await show(tester);
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(push.status, PushStatus.on);
      expect(find.text('Notifications are off'), findsNothing);
    });

    testWidgets('"Not now" hides it, but never in the profile', (tester) async {
      client.answer = false;
      await setUpWith();
      await show(tester);
      await tester.tap(find.text('Not now'));
      await tester.pump();
      expect(find.text('Notifications are off'), findsNothing);
      await show(tester, manage: true);
      expect(find.text('Open settings'), findsOneWidget);
    });

    testWidgets('blocked leads to the phone settings', (tester) async {
      client.answer = false;
      await setUpWith();
      await show(tester);
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      expect(client.settingsOpened, 1);
    });

    testWidgets('is not there without Firebase', (tester) async {
      client.configured = false;
      await setUpWith();
      await show(tester, manage: true);
      expect(find.text('Notifications are off'), findsNothing);
    });
  });

  group('the sheet on opening the app', () {
    const title = 'Turn on notifications';
    const declined = {PushService.refusedKey: true, PushService.askAgainKey: 0};
    late GoRouter router;
    late PushPrompt prompt;
    late bool updateAsking;

    Future<void> open(WidgetTester tester, {String at = '/app'}) async {
      updateAsking = false;
      Widget page(String name) => Scaffold(body: Text(name));
      router = GoRouter(
        navigatorKey: rootNavigatorKey,
        initialLocation: at,
        routes: [
          for (final path in ['/app', '/app/play', '/app/quizzes', '/auth/login'])
            GoRoute(path: path, builder: (_, _) => page(path)),
        ],
      );
      prompt = PushPrompt(push, auth, router, updateAsking: () => updateAsking);
      await tester.pumpWidget(MultiProvider(
        providers: [Provider.value(value: prefs), ChangeNotifierProvider.value(value: push)],
        child: MaterialApp.router(routerConfig: router),
      ));
      await push.start();
      prompt.start();
      addTearDown(prompt.dispose);
    }

    /// Long enough for the sheet to have come, and settled.
    Future<void> wait(WidgetTester tester, [int seconds = 5]) async {
      for (var i = 0; i < seconds; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    testWidgets('shows for a family that had them off, and turns them on', (tester) async {
      client.allowed = true;
      await setUpWith(saved: {PushService.choiceKey: 'off'});
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsOneWidget);

      await tester.tap(find.text('Turn on'));
      await wait(tester);
      expect(push.status, PushStatus.on);
      expect(api.calls, ['POST devices token-1']);
      expect(find.text(title), findsNothing);
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('does not show when they are on, or cannot be', (tester) async {
      client.allowed = true;
      await setUpWith();
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsNothing);
      prompt.dispose();

      client = FakeClient()..configured = false;
      await setUpWith();
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsNothing);
    });

    testWidgets('comes once per opening, and again on the next', (tester) async {
      await setUpWith(saved: declined);
      await open(tester);
      await wait(tester);
      await tester.tap(find.text('Not now'));
      await wait(tester);
      router.go('/app/quizzes');
      await wait(tester);
      expect(find.text(title), findsNothing);
      prompt.dispose();

      await open(tester);
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('a moment in another app is not a new opening', (tester) async {
      await setUpWith(saved: declined);
      await open(tester);
      await wait(tester);
      await tester.tap(find.text('Not now'));
      await wait(tester);
      prompt.didChangeAppLifecycleState(AppLifecycleState.paused);
      prompt.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await wait(tester);
      expect(find.text(title), findsNothing);
    });

    testWidgets('blocked, it opens the phone settings, and closes once allowed there', (tester) async {
      // An old "off" as well: allowing them in the settings must be enough.
      await setUpWith(saved: {...declined, PushService.choiceKey: 'off'});
      await open(tester);
      await wait(tester);
      await tester.tap(find.text('Turn on'));
      await wait(tester);
      expect(client.settingsOpened, 1);
      expect(client.asked, 0);
      expect(find.text(title), findsOneWidget);

      client.allowed = true;
      await push.resumed();
      await wait(tester);
      expect(push.status, PushStatus.on);
      expect(find.text(title), findsNothing);
    });

    testWidgets("never with, or straight after, Android's own question", (tester) async {
      client
        ..answer = false
        ..answering = Completer();
      await setUpWith();
      await open(tester);
      await wait(tester);
      expect(client.asked, 1);
      expect(find.text(title), findsNothing);

      client.answering!.complete();
      await wait(tester);
      expect(push.status, PushStatus.blocked);
      expect(find.text(title), findsNothing);
    });

    testWidgets('waits for a question to be over', (tester) async {
      await setUpWith(saved: declined);
      await open(tester, at: '/app/play');
      await wait(tester);
      expect(find.text(title), findsNothing);
      router.go('/app');
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('waits for another pop-up to close', (tester) async {
      await setUpWith(saved: declined);
      await open(tester);
      await tester.pump();
      showUiSheet<void>(rootNavigatorKey.currentContext!, title: 'Welcome!', builder: (_) => const Text('hi')).ignore();
      await wait(tester);
      expect(find.text(title), findsNothing);
      rootNavigatorKey.currentState!.pop();
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets("waits for Google Play's update question", (tester) async {
      await setUpWith(saved: declined);
      await open(tester);
      updateAsking = true;
      await wait(tester);
      expect(find.text(title), findsNothing);
      updateAsking = false;
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('waits for somebody to sign in', (tester) async {
      await setUpWith(saved: declined, signedIn: false);
      await open(tester, at: '/auth/login');
      await wait(tester);
      expect(find.text(title), findsNothing);
      signIn();
      router.go('/app');
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('says so when the phone could not be registered, and stays', (tester) async {
      client.allowed = true;
      await setUpWith(saved: {PushService.choiceKey: 'off'});
      api.offline = true;
      await open(tester);
      await wait(tester);
      await tester.tap(find.text('Turn on'));
      await wait(tester);
      expect(find.textContaining('That did not work'), findsOneWidget);
      expect(find.text(title), findsOneWidget);
    });
  });
}
