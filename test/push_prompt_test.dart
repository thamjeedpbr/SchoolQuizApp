import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart';
import 'package:hywill/services/app_update.dart';
import 'package:hywill/services/catalog.dart';
import 'package:hywill/services/features.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/app/push_card.dart';
import 'package:hywill/widgets/app/push_prompt.dart';

import 'push_test.dart' show FakeClient;

class _FakeApi extends ApiClient {
  _FakeApi(this.account) : super(tokenProvider: () => 't');
  Map<String, dynamic> account;
  final posts = <String>[];
  bool offline = false;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool anonymous = false}) async =>
      path == 'auth/me' ? account : throw ApiError('NOT_FOUND', path, 404);

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    if (offline) throw ApiError('NETWORK_ERROR', 'offline', 0);
    posts.add(path);
    return null;
  }
}

Map<String, dynamic> _account({List<String> missing = const []}) {
  final student = {'id': 1, 'name': 'Anu', 'medium_preference': 'en', 'is_default': true, 'profile_missing': missing};
  return {
    'id': 1,
    'name': 'Parent',
    'student': student,
    'students': [student],
  };
}

void main() {
  late FakeClient client;
  late SharedPreferences prefs;
  late AuthStore auth;
  late PushService push;
  late _FakeApi api;
  late GoRouter router;

  void signIn() => auth.setSession(
    token: 't',
    user: Account.fromJson(api.account),
    student: Student.fromJson(api.account['student'] as Map<String, dynamic>),
  );

  // Not pumpAndSettle: the app's backdrop never stops moving.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The real app on its home screen, with Firebase starting after the first frame.
  Future<void> open(
    WidgetTester tester, {
    Map<String, Object> saved = const {'sq.guide_seen': true},
    List<String> missing = const [],
    bool signedIn = true,
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    auth = AuthStore(prefs);
    api = _FakeApi(_account(missing: missing));
    if (signedIn) signIn();
    push = PushService(prefs, api, auth, client);
    router = buildRouter(auth);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => Sound(prefs)),
        Provider<ApiClient>.value(value: api),
        Provider.value(value: AuthService(api, auth)),
        Provider.value(value: prefs),
        ChangeNotifierProvider(create: (_) => AppUpdate(prefs, canInterrupt: () => false)),
        ChangeNotifierProvider.value(value: push),
        Provider(create: (_) => Catalog(api)),
        ProxyProvider<AuthStore, Features>(update: (_, auth, _) => Features(auth)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await push.start();
    await settle(tester);
  }

  int past() => DateTime.now().subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;
  int future() => DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;

  final prompt = find.byType(PushPrompt);
  Finder button(String label) => find.descendant(of: prompt, matching: find.text(label));

  setUp(() => client = FakeClient());

  testWidgets('asks after log-in, and "Turn on" registers the phone', (tester) async {
    await open(tester, signedIn: false);
    expect(prompt, findsNothing);

    signIn();
    router.go('/app');
    await settle(tester);
    expect(prompt, findsOneWidget);
    // Android's own question waits for the answer to ours.
    expect(client.asked, 0);

    await tester.tap(button('Turn on'));
    await settle(tester);
    expect(prompt, findsNothing);
    expect(client.asked, 1);
    expect(push.status, PushStatus.on);
    expect(api.posts, contains('devices'));
  });

  testWidgets('"Not now" is respected for a week', (tester) async {
    await open(tester);
    await tester.tap(button('Not now'));
    await settle(tester);
    expect(client.asked, 0);

    router.go('/app/quizzes');
    await settle(tester);
    router.go('/app');
    await settle(tester);
    expect(prompt, findsNothing);
    expect(prefs.getBool(pushAskedKey), isTrue);
    final again = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(pushAskAgainKey)!);
    expect(again.difference(DateTime.now()).inHours, inInclusiveRange(166, 168));
  });

  testWidgets('a week later it asks once more, and never again', (tester) async {
    await open(tester, saved: {'sq.guide_seen': true, pushAskedKey: true, pushAskAgainKey: past()});
    expect(prompt, findsOneWidget);
    await tester.tap(button('Not now'));
    await settle(tester);
    expect(prefs.getInt(pushAskAgainKey), 0);

    router.go('/app/quizzes');
    await settle(tester);
    router.go('/app');
    await settle(tester);
    expect(prompt, findsNothing);
  });

  testWidgets('a phone asked before dates were kept waits a week from now', (tester) async {
    await open(tester, saved: {'sq.guide_seen': true, pushAskedKey: true});
    expect(prompt, findsNothing);
    expect(prefs.getInt(pushAskAgainKey), greaterThan(DateTime.now().millisecondsSinceEpoch));
  });

  testWidgets('"Not now" on the card holds the question until it runs out', (tester) async {
    final due = {'sq.guide_seen': true, pushAskedKey: true, pushAskAgainKey: past()};
    await open(tester, saved: {...due, pushDismissedUntilKey: future()});
    expect(prompt, findsNothing);
    await tester.pumpWidget(const SizedBox());

    await open(tester, saved: {...due, pushDismissedUntilKey: past()});
    expect(prompt, findsOneWidget);
  });

  testWidgets('a refusal closes it, a failure lets them try again', (tester) async {
    await open(tester);
    api.offline = true;
    await tester.tap(button('Turn on'));
    await settle(tester);
    expect(button('That did not work. Check your connection and try again.'), findsOneWidget);

    api.offline = false;
    client.answer = false;
    await tester.tap(button('Turn on'));
    await settle(tester);
    expect(prompt, findsNothing);
    expect(push.status, PushStatus.blocked);
  });

  testWidgets('a family that has already answered is not asked', (tester) async {
    for (final saved in <Map<String, Object>>[
      {PushService.choiceKey: 'on'},
      // Turned off, or refused: not even when the week is up.
      {PushService.choiceKey: 'off', pushAskedKey: true, pushAskAgainKey: past()},
      {PushService.refusedKey: true, pushAskedKey: true, pushAskAgainKey: past()},
      {pushDismissedUntilKey: future()},
      {pushAskedKey: true, pushAskAgainKey: future()},
      {pushAskedKey: true, pushAskAgainKey: 0},
    ]) {
      await open(tester, saved: {'sq.guide_seen': true, ...saved});
      expect(prompt, findsNothing, reason: '$saved');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('waits for the welcome guide', (tester) async {
    await open(tester, saved: const {});
    expect(find.text('Welcome!'), findsOneWidget);
    expect(prompt, findsNothing);

    await tester.tap(find.text('Not now').last);
    await settle(tester);
    expect(find.text('Welcome!'), findsNothing);
    expect(prompt, findsOneWidget);
  });

  testWidgets('after the tutorial it asks on the way back', (tester) async {
    await open(tester, saved: const {});
    await tester.tap(find.text('Show me how'));
    await settle(tester);
    expect(router.state.uri.path, '/app/tutorial');
    expect(prompt, findsNothing);

    router.pop();
    await settle(tester);
    expect(prompt, findsOneWidget);
  });

  testWidgets('waits for a complete profile', (tester) async {
    await open(tester, missing: ['gender']);
    expect(prompt, findsNothing);

    api.account = _account();
    signIn();
    await settle(tester);
    expect(prompt, findsOneWidget);
  });
}
