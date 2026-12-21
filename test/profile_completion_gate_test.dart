import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/services/catalog.dart';
import 'package:hywill/state/auth_store.dart';
import 'package:hywill/widgets/profile/profile_completion_gate.dart';

/// A server that knows one account and one student, and what they lack.
class _FakeApi extends ApiClient {
  _FakeApi({required this.accountMissing, required this.studentMissing, this.student = const {}, this.method = 'off'})
    : super(tokenProvider: () => 't');

  List<String> accountMissing;
  List<String> studentMissing;
  final Map<String, dynamic> student;
  final String method;
  final posts = <String, Map<String, dynamic>>{};
  final patches = <String, Map<String, dynamic>>{};
  bool loggedOut = false;

  Map<String, dynamic> get me => {
    'id': 1,
    'name': 'RAJAN',
    'phone': accountMissing.contains('phone') ? null : '9847012345',
    'profile_missing': accountMissing,
    'students': [
      {'id': 7, 'name': 'ANU', 'medium_preference': 'ml', ...student, 'profile_missing': studentMissing},
    ],
  };

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    switch (path) {
      case 'auth/me':
        return me;
      case 'auth/phone-method':
        return {'method': method};
      case 'catalog/districts':
        return [
          {'id': 8, 'code': 'TSR', 'name_en': 'Thrissur'},
        ];
      case 'catalog/sub-districts':
        return [
          {'id': 81, 'code': 'IJK', 'name_en': 'Irinjalakuda'},
        ];
    }
    fail('unexpected GET $path');
  }

  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    final rows = [
      {'id': 501, 'code': '23001', 'name_en': 'GLPS ANANDAPURAM'},
    ];
    return Paginated(rows.map(fromJson).toList(), ApiMeta(currentPage: 1, perPage: 100, total: 1, lastPage: 1));
  }

  @override
  Future<dynamic> patch(String path, {Object? body}) async {
    patches[path] = Map<String, dynamic>.from(body! as Map);
    if (path == 'auth/me') accountMissing = [];
    if (path == 'students/7') studentMissing = [];
    return path == 'auth/me' ? me : {};
  }

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    posts[path] = body == null ? {} : Map<String, dynamic>.from(body as Map);
    switch (path) {
      case 'auth/phone/start':
        return {'reference': 'ref-1', 'method': 'otp', 'expires_in': 600, 'whatsapp': null};
      case 'auth/phone/verify':
        return {'status': 'verified'};
      case 'auth/logout':
        loggedOut = true;
        return null;
    }
    fail('unexpected POST $path');
  }
}

void main() {
  Future<void> open(WidgetTester tester, _FakeApi api) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // As cached before `profile_missing` existed: the gate must ask the server.
    final store = AuthStore(prefs)
      ..token = 't'
      ..account = Account(id: 1, name: 'RAJAN')
      ..student = Student(id: 7, name: 'ANU');
    final router = GoRouter(
      initialLocation: '/app',
      routes: [
        GoRoute(
          path: '/app',
          builder: (_, _) => const ProfileCompletionGate(child: Scaffold(body: Text('APP'))),
        ),
        GoRoute(
          path: '/auth/login',
          builder: (_, _) => const Scaffold(body: Text('LOGIN')),
        ),
      ],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          Provider<ApiClient>.value(value: api),
          Provider.value(value: AuthService(api, store)),
          Provider.value(value: Catalog(api)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save and continue'));
    await tester.pumpAndSettle();
  }

  testWidgets('a PROFILE_INCOMPLETE refusal opens the sheet with what it says is missing', (tester) async {
    await open(tester, _FakeApi(accountMissing: [], studentMissing: []));
    expect(find.text('Complete your profile'), findsNothing);

    // What main.dart's onProfileIncomplete does with the response's `missing`.
    tester.element(find.text('APP')).read<AuthStore>().applyProfileMissing(account: [], student: ['gender']);
    await tester.pumpAndSettle();

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Boy'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a complete profile is never gated', (tester) async {
    await open(tester, _FakeApi(accountMissing: [], studentMissing: []));

    expect(find.text('Complete your profile'), findsNothing);
    expect(find.text('APP'), findsOneWidget);
  });

  testWidgets('a missing number is asked for alone, with the password, and then the gate goes', (tester) async {
    final api = _FakeApi(accountMissing: ['phone'], studentMissing: []);
    await open(tester, api);

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Boy'), findsNothing);
    expect(find.text('Choose a district'), findsNothing);

    await save(tester);
    expect(find.text('Please enter your WhatsApp number.'), findsOneWidget);
    expect(find.text('Enter your password to confirm it is you.'), findsOneWidget);
    expect(api.patches, isEmpty);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '+91 98470 12345');
    await tester.enterText(fields.at(1), 'secret1');
    await save(tester);

    expect(api.patches['auth/me'], {'phone': '9847012345', 'current_password': 'secret1', 'phone_verification': null});
    expect(find.text('Complete your profile'), findsNothing);
  });

  testWidgets('gender and school go to the student, starting from what it already has', (tester) async {
    final api = _FakeApi(
      accountMissing: [],
      studentMissing: ['gender', 'school'],
      student: {'district_id': 8, 'sub_district_id': 81},
    );
    await open(tester, api);

    expect(find.byType(TextField), findsNothing);
    // The district and sub district come prefilled; the list is already there.
    expect(find.text('Thrissur'), findsOneWidget);
    expect(find.text('Irinjalakuda'), findsOneWidget);

    await save(tester);
    expect(find.text('Choose girl or boy.'), findsOneWidget);
    expect(api.patches, isEmpty);

    await tester.tap(find.text('Boy'));
    await tester.pump();
    // A second tap does not clear it.
    await tester.tap(find.text('Boy'));
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(api.patches['students/7'], {
      'gender': 'male',
      'district_id': 8,
      'sub_district_id': 81,
      'school_id': 501,
      'school_name_other': null,
    });
    expect(find.text('Complete your profile'), findsNothing);
  });

  testWidgets('"Not now - log out" is the only other way out', (tester) async {
    final api = _FakeApi(accountMissing: ['phone'], studentMissing: ['gender']);
    await open(tester, api);

    await tester.tap(find.text('Not now - log out'));
    await tester.pumpAndSettle();

    expect(api.loggedOut, isTrue);
    expect(find.text('LOGIN'), findsOneWidget);
  });

  testWidgets('with verification on, the new number is proved before it is saved', (tester) async {
    final api = _FakeApi(accountMissing: ['phone'], studentMissing: [], method: 'otp');
    await open(tester, api);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '9847012345');
    await tester.enterText(fields.at(1), 'secret1');
    await save(tester);

    expect(find.text('Verify your WhatsApp number'), findsOneWidget);
    expect(api.posts['auth/phone/start'], {'phone': '9847012345', 'purpose': 'register'});
    expect(api.patches, isEmpty);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();

    expect(api.posts['auth/phone/verify'], {'reference': 'ref-1', 'code': '123456'});
    expect(api.patches['auth/me']?['phone_verification'], 'ref-1');
    expect(find.text('Complete your profile'), findsNothing);
    expect(find.text('Verify your WhatsApp number'), findsNothing);
  });
}
