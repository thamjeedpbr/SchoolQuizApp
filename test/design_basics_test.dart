import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/screens/home/home_screen.dart';
import 'package:hywill/screens/journey/journey_screen.dart';
import 'package:hywill/screens/notifications/notifications_screen.dart';
import 'package:hywill/screens/progress/progress_screen.dart';
import 'package:hywill/screens/rewards/rewards_screen.dart';
import 'package:hywill/screens/timed/timed_screen.dart';
import 'package:hywill/services/app_update.dart';
import 'package:hywill/services/catalog.dart';
import 'package:hywill/services/features.dart';
import 'package:hywill/services/play_modes.dart';
import 'package:hywill/services/push_client.dart';
import 'package:hywill/services/push_service.dart';
import 'package:hywill/services/sound.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/theme/tokens.dart';
import 'package:hywill/widgets/app/app_shell.dart';
import 'package:hywill/widgets/dashboard/action_grid.dart';
import 'package:hywill/widgets/dashboard/common.dart';
import 'package:hywill/widgets/dashboard/stats_row.dart';
import 'package:hywill/widgets/journey/journey_node.dart';
import 'package:hywill/widgets/leaderboard/leaderboard_widgets.dart';
import 'package:hywill/widgets/quiz_pick/quiz_mode_card.dart';
import 'package:hywill/widgets/ui/ui.dart';

/// The design guide's basics: a failed page offers a way back, small buttons
/// are still easy to hit, and nothing spills on a small phone with large text.

/// A server that is down until [up] is set. It counts what was asked.
class _FlakyApi extends ApiClient {
  _FlakyApi() : super(tokenProvider: () => 't');

  bool up = false;
  final asked = <String, int>{};

  void _count(String path) {
    asked[path] = (asked[path] ?? 0) + 1;
    if (!up) throw ApiError('SERVER', 'Down', 500);
  }

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    _count(path);
    return switch (path) {
      'me/badges' => const <dynamic>[],
      _ => const <String, dynamic>{},
    };
  }

  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    _count(path);
    return Paginated<T>(<T>[], ApiMeta.fromJson(const {}));
  }
}

Future<void> _loadFonts() async {
  for (final family in const ['Baloo2', 'Manrope']) {
    final bytes = File('assets/fonts/$family.ttf').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }
}

/// A 360px-wide phone.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Not pumpAndSettle: skeletons and the backdrop never stop moving.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_FlakyApi> _open(WidgetTester tester, Widget screen) async {
  _phone(tester);
  SharedPreferences.setMockInitialValues({'sq.guide_seen': true});
  final prefs = await SharedPreferences.getInstance();
  final store = AuthStore(prefs)
    ..token = 't'
    ..account = Account(id: 1, name: 'RAJAN')
    ..student = Student(id: 7, name: 'ANU');
  final api = _FlakyApi();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider(create: (_) => Sound(prefs)),
        Provider<ApiClient>.value(value: api),
        Provider.value(value: prefs),
        ChangeNotifierProvider(create: (_) => AppUpdate(prefs, canInterrupt: () => false)),
        ChangeNotifierProvider(create: (_) => PushService(prefs, api, store, FirebasePushClient())),
        Provider(create: (_) => Catalog(api)),
        ProxyProvider<AuthStore, Features>(update: (_, auth, _) => Features(auth)),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: Scaffold(body: screen)),
    ),
  );
  await _settle(tester);
  return api;
}

Future<void> _retry(WidgetTester tester, _FlakyApi api) async {
  api.up = true;
  await tester.ensureVisible(find.text('Try again'));
  await tester.tap(find.text('Try again'));
  await _settle(tester);
}

void main() {
  setUpAll(_loadFonts);

  group('a page that failed to load offers "Try again", and it works', () {
    final screens = <String, (Widget, String)>{
      'rewards': (const RewardsScreen(), 'me/badges'),
      'progress': (const ProgressScreen(), 'me/progress'),
      'journey': (const JourneyScreen(), 'me/journey'),
      'timed': (const TimedScreen(), 'feed/timed-options'),
      'notifications': (const NotificationsScreen(), 'notifications'),
      'home': (const HomeScreen(), 'me/progress'),
    };

    for (final MapEntry(key: name, value: (screen, path)) in screens.entries) {
      testWidgets(name, (tester) async {
        final api = await _open(tester, screen);
        expect(find.text('Try again'), findsOneWidget);
        final before = api.asked[path]!;

        await _retry(tester, api);
        expect(api.asked[path], before + 1, reason: 'the same request, once more');
        expect(find.text('Try again'), findsNothing);
      });
    }

    testWidgets('notifications never say "Nothing here yet" for a failure', (tester) async {
      final api = await _open(tester, const NotificationsScreen());
      expect(find.text('Nothing here yet'), findsNothing);
      expect(find.textContaining('could not load your notifications'), findsOneWidget);

      // Once the list really is empty, it says so.
      await _retry(tester, api);
      expect(find.text('Nothing here yet'), findsOneWidget);
    });

    testWidgets('a timed quiz can still be started when its choices did not load', (tester) async {
      await _open(tester, const TimedScreen());
      expect(find.textContaining('Start'), findsWidgets);
    });
  });

  group('tap areas', () {
    testWidgets('a small button looks small and is 44px to the finger', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UiButton(key: const Key('a'), label: 'A', size: UiButtonSize.sm, onPressed: () => taps += 1),
              UiButton(key: const Key('b'), label: 'B', size: UiButtonSize.sm, onPressed: () => taps += 10),
            ],
          ),
        ),
      ));

      final a = tester.getRect(find.byKey(const Key('a')));
      final b = tester.getRect(find.byKey(const Key('b')));
      expect(a.height, kMinTap);
      expect(a.width, greaterThanOrEqualTo(kMinTap));
      expect(a.overlaps(b), isFalse, reason: 'neighbours do not share a target');

      // The top edge of the target, above the painted pill, still counts...
      await tester.tapAt(a.topCenter + const Offset(0, 1));
      expect(taps, 1);
      // ...and just across the line it is the other button's.
      await tester.tapAt(b.topCenter + const Offset(0, 1));
      expect(taps, 11);
    });

    testWidgets('the certificate button is 44px to the finger', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Center(child: LeaderboardCertificateButton(onPressed: () {})),
      ));
      expect(tester.getSize(find.byType(LeaderboardCertificateButton)).height, greaterThanOrEqualTo(kMinTap));
    });
  });

  group('nothing spills on a 360px phone', () {
    // 1.25 is the most the app lets the phone's text size grow (main.dart).
    for (final scale in const [1.0, 1.25]) {
      Future<void> show(WidgetTester tester, Widget child) async {
        _phone(tester);
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = AuthStore(prefs)..student = Student(id: 7, name: 'ANU');
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: store),
              Provider<ApiClient>.value(value: _FlakyApi()),
              ProxyProvider<AuthStore, Features>(update: (_, auth, _) => Features(auth)),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child)),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        // An overflow is reported as a test failure by the framework.
        expect(tester.takeException(), isNull);
        // And no words are cut short with "...".
        for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
          expect(p.didExceedMaxLines, isFalse, reason: 'cut off: "${p.text.toPlainText()}"');
        }
      }

      testWidgets('home stats, text x$scale', (tester) async {
        await show(tester, const DashboardStatsRow(level: 12, points: 123456, accuracy: 100, answered: 900, rank: 1234));
      });

      testWidgets('home quick links, text x$scale', (tester) async {
        await show(tester, const DashboardActionGrid(unread: 11));
      });

      testWidgets('quiz mode tiles, text x$scale', (tester) async {
        await show(
          tester,
          EqualGrid(columns: 3, gap: 10, children: [for (final m in PlayModes.modes()) QuizModeCard(mode: m)]),
        );
      });

      testWidgets('small buttons side by side, text x$scale', (tester) async {
        await show(
          tester,
          Row(
            children: [
              Expanded(child: Text('Class 6 · Malayalam · LSS', style: AppText.body(size: AppText.sm))),
              UiButton(label: 'Edit', variant: UiButtonVariant.ghost, size: UiButtonSize.sm, onPressed: () {}),
              UiButton(label: 'Switch to', size: UiButtonSize.sm, onPressed: () {}),
            ],
          ),
        );
      });

      testWidgets('a locked journey level, text x$scale', (tester) async {
        final time = ValueNotifier<double>(0);
        addTearDown(time.dispose);
        await show(
          tester,
          SizedBox(
            height: 140,
            child: JourneyNode(
              level: JourneyLevel.fromJson(const {
                'number': 14,
                'title': 'Grand Champion',
                'xp_required': 20000,
                'xp_to_unlock': 12345,
                'state': 'locked',
              }),
              tagOnLeft: true,
              time: time,
              onOpen: () {},
            ),
          ),
        );
      });

      testWidgets('the bottom bar, text x$scale', (tester) async {
        await show(tester, const AppBottomNav(location: '/app'));
      });
    }
  });
}
