import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/models/models.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/app/app_shell.dart';
import 'package:hywill/widgets/app/welcome_guide.dart';
import 'package:hywill/widgets/tutorial/topic_icon.dart';
import 'package:hywill/widgets/ui/ui.dart';

void main() {
  Future<SharedPreferences> openHome(WidgetTester tester, {Map<String, Object> saved = const {}}) async {
    SharedPreferences.setMockInitialValues(saved);
    final prefs = await SharedPreferences.getInstance();
    final auth = AuthStore(prefs)..student = Student.fromJson({'id': 1, 'name': 'Anu', 'medium_preference': 'en'});
    final router = GoRouter(
      initialLocation: '/app',
      routes: [
        GoRoute(path: '/app', builder: (_, _) => const _Home()),
        GoRoute(path: '/app/tutorial', builder: (_, _) => const Scaffold(body: Text('TUTORIAL PAGE'))),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [Provider.value(value: prefs), ChangeNotifierProvider.value(value: auth)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('the first open offers the guide and leads to the tutorial', (tester) async {
    final prefs = await openHome(tester);

    await tester.tap(find.text('Show me how'));
    await tester.pumpAndSettle();

    expect(find.text('TUTORIAL PAGE'), findsOneWidget);
    expect(prefs.getBool(welcomeGuideSeenKey), isTrue);
  });

  testWidgets('"Not now" closes the guide and it is remembered', (tester) async {
    final prefs = await openHome(tester);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(find.text('Show me how'), findsNothing);
    expect(find.text('TUTORIAL PAGE'), findsNothing);
    expect(prefs.getBool(welcomeGuideSeenKey), isTrue);
  });

  testWidgets('it does not come back on the next open', (tester) async {
    await openHome(tester, saved: {welcomeGuideSeenKey: true});

    expect(find.text('Show me how'), findsNothing);
  });

  test('every mapped topic icon exists, and Tutorial is not a tab', () {
    expect(UiIcon.available, containsAll(TutorialTopicIcon.artwork.values));
    expect(appNav.map((i) => i.to), containsAll(TutorialTopicIcon.nav.values));
    expect(appNav.map((i) => i.to), isNot(contains('/app/tutorial')));
  });
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => maybeShowWelcomeGuide(context));
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('HOME'));
}
