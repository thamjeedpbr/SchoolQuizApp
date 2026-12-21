import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/screens/auth/login_screen.dart';
import 'package:hywill/state/auth_store.dart';

/// Answers the phone-verification calls and records what log-in sends.
class _FakeApi extends ApiClient {
  _FakeApi({this.method = 'off'}) : super(tokenProvider: () => null);

  /// What `auth/phone-method` answers.
  final String method;

  final posts = <String, List<Map<String, dynamic>>>{};

  /// What `GET auth/phone/{reference}` answers next.
  String status = 'pending';

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    if (path == 'auth/phone-method') return {'method': method};
    if (path == 'auth/phone/ref-1') return {'status': status};
    throw StateError('unexpected GET $path');
  }

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    final sent = Map<String, dynamic>.from(body! as Map);
    posts.putIfAbsent(path, () => []).add(sent);
    switch (path) {
      case 'auth/phone/start':
        return {
          'reference': 'ref-1',
          'method': method,
          'expires_in': 600,
          'whatsapp': method == 'whatsapp'
              ? {'number': '919000000000', 'text': 'VERIFY ABCDE12345', 'url': 'https://wa.me/919000000000'}
              : null,
        };
      case 'auth/phone/verify':
        return {'status': 'verified'};
      case 'auth/phone/login':
        return {
          'token': 't',
          'user': {'id': 1, 'name': 'RAJAN', 'phone': '9847012345'},
          'student': {'id': 1, 'name': 'ANU', 'medium_preference': 'ml'},
        };
    }
    throw StateError('unexpected POST $path');
  }
}

void main() {
  Future<void> open(WidgetTester tester, _FakeApi api) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final store = AuthStore(await SharedPreferences.getInstance());
    final router = GoRouter(
      initialLocation: '/auth/login',
      routes: [
        GoRoute(path: '/auth/login', builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: '/app',
          builder: (_, _) => const Scaffold(body: Text('HOME')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          Provider<ApiClient>.value(value: api),
          Provider.value(value: AuthService(api, store)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('with verification off there is only the password form', (tester) async {
    await open(tester, _FakeApi());

    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Forgot your password?'), findsOneWidget);
  });

  testWidgets('WhatsApp mode: one tap sends the message, and the reply signs in with no password', (tester) async {
    final api = _FakeApi(method: 'whatsapp');
    await open(tester, api);

    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+91 98470 12345');
    await tester.tap(find.text('Send on WhatsApp'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(api.posts['auth/phone/start'], [
      {'phone': '9847012345', 'purpose': 'login'},
    ]);
    expect(api.posts['auth/phone/login'], isNull);

    // The webhook has seen the message: the next poll signs the child in.
    api.status = 'verified';
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 500));

    expect(api.posts['auth/phone/login']?.single['reference'], 'ref-1');
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('a number that is not an Indian mobile is refused before anything is sent', (tester) async {
    final api = _FakeApi(method: 'whatsapp');
    await open(tester, api);

    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.text('Send on WhatsApp'));
    await tester.pumpAndSettle();

    expect(api.posts['auth/phone/start'], isNull);
  });

  testWidgets('OTP mode: the code is typed, then the child is signed in', (tester) async {
    final api = _FakeApi(method: 'otp');
    await open(tester, api);

    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.tap(find.text('Send me a code'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();

    expect(api.posts['auth/phone/verify']?.single, {'reference': 'ref-1', 'code': '123456'});
    expect(api.posts['auth/phone/login']?.single['reference'], 'ref-1');
    expect(find.text('HOME'), findsOneWidget);
  });
}
