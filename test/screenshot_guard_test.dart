import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/services/screenshot_guard.dart';

class _FakeApi extends ApiClient {
  _FakeApi(this.blocked) : super(tokenProvider: () => null);

  /// Null: the server cannot be reached.
  List<String>? blocked;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool anonymous = false}) async {
    expect(path, 'app-config');
    if (blocked == null) throw ApiError('NETWORK_ERROR', 'offline', 0);
    return {
      'screenshots': {'blocked': blocked},
    };
  }
}

void main() {
  const channel = MethodChannel('hywill/screenshots');

  test('every page has the name the admin panel gives it', () {
    const pages = {
      '/app/play': 'questions',
      '/app': 'home',
      '/app/quizzes': 'quizzes',
      '/app/quizzes/12': 'quizzes',
      '/app/quizzes/type/video': 'quizzes',
      '/app/practice': 'quizzes',
      '/app/timed': 'quizzes',
      '/app/journey': 'journey',
      '/app/leaderboards': 'leaderboards',
      '/app/progress': 'progress',
      '/app/rewards': 'rewards',
      '/app/profile': 'profile',
      '/app/subscription': 'subscription',
      '/app/help': 'help_desk',
      '/app/help/new': 'help_desk',
      '/app/notifications': 'notifications',
      '/app/tutorial': 'tutorial',
      '/auth/login': 'login',
      '/auth/forgot-password': 'login',
      '/auth/whatsapp': 'login',
      '/auth/register': 'registration',
    };
    pages.forEach((path, key) => expect(screenKey(path), key, reason: path));
    expect(screenKey('/elsewhere'), isNull);
  });

  Future<(GoRouter, List<bool>, ScreenshotGuard)> open(
    WidgetTester tester,
    _FakeApi api, {
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    final told = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      told.add(call.arguments as bool);
      return null;
    });

    final router = GoRouter(
      initialLocation: '/app',
      routes: [
        for (final path in ['/app', '/app/play', '/app/profile'])
          GoRoute(path: path, builder: (_, _) => Text(path, textDirection: TextDirection.ltr)),
      ],
    );
    final guard = ScreenshotGuard(await SharedPreferences.getInstance(), api, router)..start();
    addTearDown(guard.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.pump(ScreenshotGuard.allowAfter);
    return (router, told, guard);
  }

  testWidgets('blocks on the questions only, and not until they are off screen', (tester) async {
    final (router, told, _) = await open(tester, _FakeApi(['questions']));
    expect(told, [false]);

    router.push('/app/play');
    await tester.pumpAndSettle();
    expect(told, [false, true]);

    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(told, [false, true], reason: 'the question is still sliding away');
    await tester.pump(ScreenshotGuard.allowAfter);
    expect(told, [false, true, false]);
  });

  testWidgets('follows the list an administrator changed, at once', (tester) async {
    final api = _FakeApi(['questions']);
    final (router, told, guard) = await open(tester, api);

    api.blocked = ['home'];
    await guard.refresh();
    await tester.pump();
    expect(told, [false, true]);

    router.push('/app/play');
    await tester.pumpAndSettle();
    await tester.pump(ScreenshotGuard.allowAfter);
    expect(told, [false, true, false]);
  });

  testWidgets('offline, it keeps the last list, or blocks the questions', (tester) async {
    final (router, told, _) = await open(tester, _FakeApi(null), saved: {
      'sq.screenshots.blocked': ['profile'],
    });
    expect(told, [false]);
    router.push('/app/profile');
    await tester.pumpAndSettle();
    expect(told, [false, true]);
  });

  testWidgets('never told anything, it blocks the questions', (tester) async {
    final (router, told, _) = await open(tester, _FakeApi(null));
    router.push('/app/play');
    await tester.pumpAndSettle();
    expect(told, [false, true]);
  });
}
