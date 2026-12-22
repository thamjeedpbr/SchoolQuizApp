import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hywill/api/api_client.dart';
import 'package:hywill/services/features.dart';

/// A plan that lapses while a screen is open must land on the plans page, not
/// an error: `Features.followLock` is what the gated screens call on a refusal.
void main() {
  Future<(GoRouter, BuildContext)> pump(WidgetTester tester) async {
    late BuildContext screen;
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) {
          screen = context;
          return const Text('progress');
        },
      ),
      GoRoute(path: '/app/subscription', builder: (_, _) => const Text('plans')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    return (router, screen);
  }

  testWidgets('FEATURE_LOCKED goes to the plans page, told what was locked', (tester) async {
    final (router, screen) = await pump(tester);

    final followed = Features.followLock(
      screen,
      ApiError('FEATURE_LOCKED', 'Locked', 402, const {}, 'progress_stats'),
    );
    await tester.pumpAndSettle();

    expect(followed, isTrue);
    expect(find.text('plans'), findsOneWidget);
    expect(router.state.uri.toString(), '/app/subscription?unlock=progress_stats');
  });

  testWidgets('any other failure is left to the screen', (tester) async {
    final (router, screen) = await pump(tester);

    expect(Features.followLock(screen, ApiError('NETWORK_ERROR', 'Offline', 0)), isFalse);
    expect(Features.followLock(screen, ApiError('SUBSCRIPTION_REQUIRED', 'Plans', 402)), isFalse);
    expect(Features.followLock(screen, Exception('boom')), isFalse);
    await tester.pumpAndSettle();

    expect(find.text('progress'), findsOneWidget);
    expect(router.state.uri.toString(), '/');
  });
}
