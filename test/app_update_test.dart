import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart' show rootNavigatorKey;
import 'package:hywill/screens/play/play_screen.dart';
import 'package:hywill/services/app_update.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/app/push_sheet.dart';
import 'package:hywill/widgets/app/update_sheet.dart';
import 'package:hywill/widgets/ui/ui.dart';

import 'push_test.dart' show FakeClient;

/// A daily quiz of one question.
class _QuizApi extends ApiClient {
  _QuizApi() : super(tokenProvider: () => 't');

  Map<String, dynamic> _quiz(int answered) => {
    'id': 1,
    'date': '2026-12-24',
    'total': 1,
    'answered': answered,
    'correct': answered,
    'next_quiz_at': DateTime.now().add(const Duration(hours: 5)).toIso8601String(),
  };

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async => {
    ..._quiz(0),
    'questions': [
      {
        'id': 9,
        'type': 'mcq',
        'body': 'What is 2 + 2?',
        'options': [
          {'id': 1, 'body': 'Four'},
          {'id': 2, 'body': 'Five'},
        ],
      },
    ],
  };

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async => {
    'answer': {'question_id': 9, 'is_correct': true, 'points_awarded': 20},
    'daily_quiz': _quiz(1),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const play = MethodChannel('de.ffuf.in_app_update/methods');
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const title = 'A new version is here!';
  const pushTitle = 'Turn on notifications';

  /// What Google Play was asked, and which pages were opened.
  late List<String> calls;

  /// How Play answers: 1 up to date, 2 newer, 3 an update was left unfinished.
  late int availability;
  late bool immediate;

  /// The check fails (no internet, not installed from Play), or never answers.
  late bool noAnswer;
  late bool silent;

  /// How Play's own update ends; null when it says nothing.
  late String? ending;
  late bool storeOpens;

  setUp(() {
    calls = [];
    availability = 2;
    immediate = true;
    noAnswer = silent = false;
    ending = 'USER_DENIED_UPDATE';
    storeOpens = true;

    messenger.setMockMethodCallHandler(play, (call) async {
      calls.add(call.method);
      if (call.method == 'performImmediateUpdate') {
        if (ending == null) return Completer<Object?>().future;
        throw PlatformException(code: ending!);
      }
      if (silent) return Completer<Object?>().future;
      if (noAnswer) throw PlatformException(code: 'TASK_FAILURE');
      return {
        'updateAvailability': availability,
        'immediateAllowed': immediate,
        'flexibleAllowed': true,
        'availableVersionCode': 10031,
        'installStatus': 0,
        'packageName': 'com.hywill.learning',
        'updatePriority': 0,
      };
    });
    messenger.setMockMethodCallHandler(launcher, (call) async {
      if (call.method == 'launch') calls.add((call.arguments as Map)['url'] as String);
      return storeOpens;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(play, null);
    messenger.setMockMethodCallHandler(launcher, null);
  });

  late AppUpdate update;
  late GoRouter router;

  /// Opens the app at [at], as `main.dart` does, with notifications off.
  Future<void> open(WidgetTester tester, {String at = '/app', String? medium = 'en'}) async {
    SharedPreferences.setMockInitialValues({PushService.refusedKey: true, PushService.askAgainKey: 0});
    final prefs = await SharedPreferences.getInstance();
    final auth = AuthStore(prefs);
    final api = _QuizApi();
    if (medium != null) {
      auth
        ..token = 't'
        ..account = Account(id: 1, name: 'Parent')
        ..student = Student(id: 7, name: 'Anu', mediumPreference: medium);
    }
    router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: at,
      routes: [
        GoRoute(path: '/app/play', builder: (_, s) => PlayScreen(query: s.uri.queryParameters)),
        for (final path in ['/app', '/app/quizzes', '/app/help/new', '/auth/login'])
          GoRoute(path: path, builder: (_, _) => Scaffold(body: Text(path))),
      ],
    );
    final push = PushService(prefs, api, auth, FakeClient());
    update = AppUpdate();
    final updatePrompt = UpdatePrompt(update, auth, router);
    final pushPrompt = PushPrompt(push, auth, router, updateAsking: () => update.checking || update.needed);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: push),
        ChangeNotifierProvider(create: (_) => Sound(prefs)),
        Provider<ApiClient>.value(value: api),
        Provider.value(value: prefs),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await push.start();
    update.start();
    updatePrompt.start();
    pushPrompt.start();
    addTearDown(() {
      updatePrompt.dispose();
      pushPrompt.dispose();
      update.dispose();
    });
  }

  /// Never both at once, whatever happens.
  Future<void> wait(WidgetTester tester, [int seconds = 5]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text(title).evaluate().length + find.text(pushTitle).evaluate().length, lessThan(2));
    }
  }

  void leave() {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
    }
  }

  void comeBack() {
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
    }
  }

  group('opening the app', () {
    testWidgets('a newer version brings the sheet, with one button', (tester) async {
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsOneWidget);
      expect(find.byType(UiButton), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);
    });

    testWidgets('an update left unfinished counts too', (tester) async {
      availability = 3;
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('up to date, there is no sheet', (tester) async {
      availability = 1;
      await open(tester);
      await wait(tester);
      expect(calls, ['checkForUpdate']);
      expect(find.text(title), findsNothing);
    });

    testWidgets('no answer from Play leaves the app open', (tester) async {
      noAnswer = true;
      await open(tester);
      await wait(tester);
      expect(find.text(title), findsNothing);
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('silence from Play holds nothing up for ever', (tester) async {
      silent = true;
      await open(tester);
      await wait(tester);
      expect(find.text('/app'), findsOneWidget);
      expect(find.text(pushTitle), findsNothing);
      await wait(tester, 10);
      expect(update.checking, isFalse);
      expect(find.text(pushTitle), findsOneWidget);
    });

    testWidgets('an iPhone is never asked to update', variant: TargetPlatformVariant.only(TargetPlatform.iOS), (
      tester,
    ) async {
      await open(tester);
      await wait(tester);
      expect(calls, isEmpty);
      expect(find.text(title), findsNothing);
    });

    testWidgets('a family that is signed out is asked too, in English', (tester) async {
      await open(tester, at: '/auth/login', medium: null);
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('a Malayalam student reads it in Malayalam', (tester) async {
      await open(tester, medium: 'ml');
      await wait(tester);
      expect(find.text('പുതിയ പതിപ്പ് എത്തി!'), findsOneWidget);
      expect(find.text('അപ്ഡേറ്റ് ചെയ്യൂ'), findsOneWidget);
    });
  });

  group('compulsory', () {
    testWidgets('back, a tap outside and a swipe do not close it', (tester) async {
      await open(tester);
      await wait(tester);

      await tester.binding.handlePopRoute();
      await wait(tester, 1);
      expect(find.text(title), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await wait(tester, 1);
      expect(find.text(title), findsOneWidget);
      await tester.fling(find.text(title), const Offset(0, 500), 2000);
      await wait(tester, 1);
      expect(find.text(title), findsOneWidget);
      expect(find.bySemanticsLabel('Close'), findsNothing);
    });

    testWidgets('it is there again on coming back without updating', (tester) async {
      await open(tester);
      await wait(tester);
      leave();
      comeBack();
      await wait(tester);
      expect(calls, ['checkForUpdate', 'checkForUpdate']);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('a version released while the app was away is found on return', (tester) async {
      availability = 1;
      await open(tester, at: '/app');
      await wait(tester);
      await tester.tap(find.text('Not now'));
      await wait(tester, 1);
      availability = 2;
      leave();
      comeBack();
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('coming back with no internet lets the child in', (tester) async {
      await open(tester);
      await wait(tester);
      noAnswer = true;
      leave();
      comeBack();
      await wait(tester, 1);
      expect(find.text(title), findsNothing);
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('a page change under it, or a page opened over it, does not lose it', (tester) async {
      await open(tester);
      await wait(tester);
      router.go('/app/quizzes');
      await wait(tester);
      expect(find.text(title), findsOneWidget);
      router.push('/app');
      await wait(tester);
      expect(find.text(title).hitTestable(), findsOneWidget);
    });
  });

  group('Update', () {
    Future<void> tapUpdate(WidgetTester tester) async {
      await open(tester);
      await wait(tester);
      calls.clear();
      await tester.tap(find.text('Update'));
      await wait(tester, 1);
    }

    testWidgets("starts Play's own update; cancelled, the sheet is still there and works again", (tester) async {
      await tapUpdate(tester);
      expect(calls, ['performImmediateUpdate']);
      expect(find.text(title), findsOneWidget);

      calls.clear();
      await tester.tap(find.text('Update'));
      await wait(tester, 1);
      // Play's answer is good for one try, so it is asked afresh.
      expect(calls, ['checkForUpdate', 'performImmediateUpdate']);
    });

    testWidgets('opens the Play Store when the update fails', (tester) async {
      ending = 'IN_APP_UPDATE_FAILED';
      await tapUpdate(tester);
      expect(calls, ['performImmediateUpdate', 'market://details?id=com.hywill.learning']);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('opens the Play Store when Play does not allow it', (tester) async {
      immediate = false;
      await tapUpdate(tester);
      expect(calls, ['market://details?id=com.hywill.learning']);
    });

    testWidgets('says so when nothing opened', (tester) async {
      immediate = storeOpens = false;
      await tapUpdate(tester);
      expect(calls.last, startsWith('https://play.google.com/'));
      expect(find.textContaining('That did not work'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);
    });

    testWidgets('the button comes back when Play never says how it ended', (tester) async {
      ending = null;
      await tapUpdate(tester);
      expect(tester.widget<UiButton>(find.byType(UiButton)).loading, isTrue);
      await wait(tester, 8);
      expect(tester.widget<UiButton>(find.byType(UiButton)).loading, isFalse);
    });
  });

  group('waits its turn', () {
    testWidgets('until a running quiz is finished', (tester) async {
      await open(tester, at: '/app/play?daily=1');
      await wait(tester, 10);
      expect(update.needed, isTrue);
      expect(find.text('What is 2 + 2?'), findsOneWidget);
      expect(find.text(title), findsNothing);

      await tester.tap(find.text('Four'));
      await wait(tester, 1);
      if (find.text('Check my answer').evaluate().isNotEmpty) await tester.tap(find.text('Check my answer'));
      await wait(tester, 10);
      expect(find.text(title), findsNothing);

      await tester.tap(find.textContaining('Next'));
      await wait(tester, 2);
      expect(find.text('Daily quiz done!'), findsOneWidget);
      expect(find.text(title), findsNothing);
      await wait(tester, 6);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('until a quiz is left half-way', (tester) async {
      await open(tester, at: '/app/play?daily=1');
      await wait(tester);
      router.go('/app');
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('until a help desk message is sent', (tester) async {
      await open(tester, at: '/app/help/new');
      await wait(tester);
      expect(find.text(title), findsNothing);
    });

    testWidgets('until another pop-up closes, then before the notifications sheet', (tester) async {
      await open(tester);
      await tester.pump();
      showUiSheet<void>(rootNavigatorKey.currentContext!, title: 'Welcome!', builder: (_) => const Text('hi')).ignore();
      await wait(tester);
      expect(find.text(title), findsNothing);
      rootNavigatorKey.currentState!.pop();
      await wait(tester, 15);
      expect(find.text(title), findsOneWidget);
    });

    testWidgets('until an open notifications sheet is answered', (tester) async {
      availability = 1;
      await open(tester);
      await wait(tester);
      expect(find.text(pushTitle), findsOneWidget);
      availability = 2;
      leave();
      comeBack();
      await wait(tester);
      expect(find.text(title), findsNothing);
      await tester.tap(find.text('Not now'));
      await wait(tester);
      expect(find.text(title), findsOneWidget);
    });
  });

  test('quizzes, help desk messages and sign-up forms are protected', () {
    for (final path in ['/app/play', '/app/help/new', '/app/help/12', '/auth/register', '/auth/reset-password']) {
      expect(canInterruptForUpdate(path), isFalse, reason: path);
    }
    for (final path in ['/app', '/app/quizzes', '/app/help', '/app/profile', '/auth/login']) {
      expect(canInterruptForUpdate(path), isTrue, reason: path);
    }
  });
}
