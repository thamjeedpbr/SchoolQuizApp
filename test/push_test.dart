import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/services/notification_target.dart';
import 'package:hywill/services/push_client.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/app/push_card.dart';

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

  final token = StreamController<String>.broadcast(sync: true);
  final foreground = StreamController<PushText>.broadcast(sync: true);
  final tap = StreamController<NotificationTarget>.broadcast(sync: true);

  @override
  Future<bool> init() async => configured;
  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> askPermission() async {
    asked++;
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
  Stream<PushText> get onForeground => foreground.stream;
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

  test('nothing is asked or registered until the family turns it on', () async {
    await setUpWith();
    await push.start();
    await settle();
    expect(push.status, PushStatus.off);
    expect(client.asked, 0);
    expect(api.calls, isEmpty);

    await push.enable();
    expect(push.status, PushStatus.on);
    expect(api.calls, ['POST devices token-1']);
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

  test('a refusal is blocked, until it is allowed in the settings', () async {
    client.answer = false;
    await setUpWith();
    await push.start();
    await push.enable();
    expect(push.status, PushStatus.blocked);
    expect(api.calls, isEmpty);

    client.allowed = true;
    await push.resumed();
    expect(push.status, PushStatus.off);
  });

  test('a failed registration does not claim to be on', () async {
    await setUpWith();
    await push.start();
    api.offline = true;
    await expectLater(push.enable(), throwsA(anything));
    expect(push.status, PushStatus.off);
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

  test('turning off tells the server and stays off next launch', () async {
    await setUpWith();
    await push.start();
    await push.enable();
    await push.disable();
    expect(push.status, PushStatus.off);
    expect(api.calls.last, 'DELETE devices token-1');
    expect(prefs.getString(PushService.choiceKey), 'off');
  });

  test('a push with the app open refreshes the bell and shows a banner', () async {
    await setUpWith();
    PushText? shown;
    push.banner = (t) => shown = t;
    await push.start();
    client.foreground.add((title: 'New badge', body: 'Well done', target: const NotificationTarget(destination: 'badges')));
    expect(shown?.title, 'New badge');
    expect(shown?.target.path, '/app/rewards');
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

    testWidgets('invites, and goes once turned on', (tester) async {
      await setUpWith();
      await show(tester);
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(push.status, PushStatus.on);
      expect(find.text('Get notified'), findsNothing);
    });

    testWidgets('"Not now" hides the invitation, never the profile control', (tester) async {
      await setUpWith();
      await show(tester);
      await tester.tap(find.text('Not now'));
      await tester.pump();
      expect(find.text('Get notified'), findsNothing);
      await show(tester, manage: true);
      expect(find.text('Turn on'), findsOneWidget);
    });

    testWidgets('blocked leads to the phone settings', (tester) async {
      await setUpWith(saved: {PushService.refusedKey: true});
      await show(tester, manage: true);
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      expect(client.settingsOpened, 1);
    });

    testWidgets('is not there without Firebase', (tester) async {
      client.configured = false;
      await setUpWith();
      await show(tester, manage: true);
      expect(find.text('Notifications'), findsNothing);
    });
  });
}
