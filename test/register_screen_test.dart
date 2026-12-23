import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/screens/auth/register_screen.dart';
import 'package:hywill/services/catalog.dart';
import 'package:hywill/state/auth_store.dart';

/// Answers the catalog lookups and records what sign-up sends.
class _FakeApi extends ApiClient {
  _FakeApi({this.registerError, this.method = 'off', this.rejectFirstProof = false}) : super(tokenProvider: () => null);

  final ApiError? registerError;

  /// What `auth/phone-method` answers.
  final String method;

  /// The first proof comes back PHONE_NOT_VERIFIED (it expired on the way).
  bool rejectFirstProof;
  final posts = <String, List<Map<String, dynamic>>>{};

  /// What `auth/register/check` answers.
  Map<String, dynamic> check = {'status': 'new', 'details': null};
  bool checkFails = false;

  /// The form `auth/register/start` was given to keep.
  Map<String, dynamic>? saved;
  int _starts = 0;
  Map<String, dynamic>? registered;
  final schoolPages = <int>[];

  @override
  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) async {
    switch (path) {
      case 'catalog/grades':
        return [
          {'id': 4, 'number': 4, 'name': 'Class 4'},
        ];
      case 'catalog/exam-categories':
        return [
          {
            'id': 1,
            'code': 'LSS',
            'name': 'LSS',
            'is_published': true,
            'grades': [
              {'id': 4, 'number': 4, 'name': 'Class 4'},
            ],
          },
        ];
      case 'catalog/districts':
        return [
          {'id': 8, 'code': 'TSR', 'name_en': 'Thrissur'},
        ];
      case 'auth/phone-method':
        return {'method': method};
      case 'catalog/sub-districts':
        expect(query?['district_id'], 8);
        return [
          {'id': 81, 'code': 'IJK', 'name_en': 'Irinjalakuda'},
        ];
    }
    fail('unexpected GET $path');
  }

  /// Two pages of schools, to prove every page is read.
  @override
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    expect(path, 'catalog/schools');
    expect(query?['sub_district_id'], 81);
    final page = query?['page'] as int;
    schoolPages.add(page);
    final rows = page == 1
        ? [
            {'id': 501, 'code': '23001', 'name_en': 'GLPS ANANDAPURAM', 'place': 'Anandapuram'},
          ]
        : [
            {'id': 502, 'code': '23002', 'name_en': 'GLPS KARUVANNUR', 'place': 'Karuvannur'},
          ];
    return Paginated(rows.map(fromJson).toList(), ApiMeta(currentPage: page, perPage: 1, total: 2, lastPage: 2));
  }

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    final sent = Map<String, dynamic>.from(body! as Map);
    posts.putIfAbsent(path, () => []).add(sent);
    switch (path) {
      case 'auth/register/check':
        if (checkFails) throw ApiError('NETWORK', 'No connection', 0);
        return check;
      case 'auth/register/start':
        if (registerError != null) throw registerError!;
        saved = sent;
        _starts++;
        return {'reference': 'ref-$_starts', 'method': 'otp', 'expires_in': 600, 'whatsapp': null};
      case 'auth/phone/verify':
        return {'status': 'verified'};
    }
    // Not `expect`: this can run inside a pending enterText, which test guards refuse.
    if (path != 'auth/register' && path != 'auth/register/finish') throw StateError('unexpected POST $path');
    if (path == 'auth/register') registered = sent;
    if (rejectFirstProof) {
      rejectFirstProof = false;
      throw ApiError('PHONE_NOT_VERIFIED', 'Please verify your WhatsApp number again.', 422);
    }
    if (registerError != null) throw registerError!;
    return {
      'token': 't',
      'user': {'id': 1, 'name': 'RAJAN', 'phone': '9847012345'},
      'student': {'id': 1, 'name': 'ANU', 'medium_preference': 'ml'},
    };
  }
}

void main() {
  Future<void> open(WidgetTester tester, _FakeApi api) async {
    tester.view.physicalSize = const Size(1200, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AuthStore(prefs);
    final router = GoRouter(
      initialLocation: '/auth/register',
      routes: [
        GoRoute(path: '/auth/register', builder: (_, _) => const RegisterScreen()),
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
          Provider.value(value: Catalog(api)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String field, String option) async {
    await tester.tap(find.text(field));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  /// Everything but the school, with the WhatsApp number pasted in full.
  Future<void> fillAccount(WidgetTester tester) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '+91 98470 12345');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), 'rajan');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.enterText(fields.at(3), 'secret1');
    await tester.enterText(fields.at(4), 'anu');
    await tester.tap(find.text('Girl'));
    await choose(tester, 'Choose a class', 'Class 4');
    await choose(tester, 'Choose a district', 'Thrissur');
    await choose(tester, 'Choose a sub district', 'Irinjalakuda');
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();
  }

  testWidgets('there is no email field, and +91 is fixed beside the number', (tester) async {
    await open(tester, _FakeApi());

    expect(find.text('Email address'), findsNothing);
    expect(find.text('+91'), findsOneWidget);
  });

  testWidgets('a school picked from the list is sent with its district and sub district', (tester) async {
    final api = _FakeApi();
    await open(tester, api);
    await fillAccount(tester);

    expect(api.schoolPages, [1, 2]);
    expect(find.text('My school is not in this list'), findsOneWidget);

    await tester.tap(find.text('GLPS KARUVANNUR'));
    await tester.pumpAndSettle();
    // The list collapses to the choice.
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('My school is not in this list'), findsNothing);

    await submit(tester);

    final sent = api.registered!;
    expect(sent.containsKey('email'), isFalse);
    expect(sent['phone'], '9847012345');
    expect(sent['gender'], 'female');
    expect(sent['grade_id'], 4);
    expect(sent['district_id'], 8);
    expect(sent['sub_district_id'], 81);
    expect(sent['school_id'], 502);
    expect(sent['school_name_other'], isNull);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('a school missing from the list is typed, and the name is required', (tester) async {
    final api = _FakeApi();
    await open(tester, api);
    await fillAccount(tester);

    await tester.tap(find.text('My school is not in this list'));
    await tester.pumpAndSettle();

    await submit(tester);
    expect(api.registered, isNull);
    expect(find.text("Please type your school's name."), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'st marys lps');
    await submit(tester);

    final sent = api.registered!;
    expect(sent['district_id'], 8);
    expect(sent['sub_district_id'], 81);
    expect(sent['school_id'], isNull);
    expect(sent['school_name_other'], 'ST MARYS LPS');
  });

  testWidgets('nothing is sent without a WhatsApp number, gender or school', (tester) async {
    final api = _FakeApi();
    await open(tester, api);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your WhatsApp number.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.pumpAndSettle();
    await submit(tester);

    expect(api.registered, isNull);
    expect(find.text('Choose girl or boy.'), findsOneWidget);
    expect(find.text('Choose your district.'), findsOneWidget);
    expect(find.text('Choose your sub district.'), findsOneWidget);
  });

  testWidgets("the server's messages land on their fields", (tester) async {
    final api = _FakeApi(
      registerError: ApiError('VALIDATION_FAILED', 'The given data was invalid.', 422, {
        'phone': ['This WhatsApp number is already registered.'],
        'school_id': ['That school is not in the chosen sub district.'],
      }),
    );
    await open(tester, api);
    await fillAccount(tester);
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();

    await submit(tester);

    expect(find.text('This WhatsApp number is already registered.'), findsOneWidget);
    expect(find.text('That school is not in the chosen sub district.'), findsOneWidget);
  });

  testWidgets('with verification off, no proof is asked for', (tester) async {
    final api = _FakeApi();
    await open(tester, api);
    await fillAccount(tester);
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();

    await submit(tester);

    expect(api.posts['auth/register/start'], isNull);
    expect(api.registered, isNotNull);
  });

  Future<void> typeCode(WidgetTester tester) async {
    expect(find.text('Verify your WhatsApp number'), findsOneWidget);
    await tester.enterText(find.byType(TextField).hitTestable(), '123456');
    await tester.pumpAndSettle();
  }

  testWidgets('with verification on, the form is saved, the number proved, then signed in', (tester) async {
    final api = _FakeApi(method: 'otp');
    await open(tester, api);
    await fillAccount(tester);
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();

    await submit(tester);
    expect(api.registered, isNull);
    expect(api.saved!['phone'], '9847012345');
    expect(api.saved!['school_id'], 501);

    await typeCode(tester);

    expect(api.posts['auth/phone/verify'], [
      {'reference': 'ref-1', 'code': '123456'},
    ]);
    expect(api.posts['auth/register/finish']!.single['reference'], 'ref-1');
    expect(api.registered, isNull);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('going back keeps the form, and a stale proof returns to it', (tester) async {
    final api = _FakeApi(method: 'otp', rejectFirstProof: true);
    await open(tester, api);
    await fillAccount(tester);
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();

    await submit(tester);
    await tester.tap(find.text('Change the number'));
    await tester.pumpAndSettle();
    // Everything typed, and the school, is still there.
    expect(find.text('GLPS ANANDAPURAM'), findsOneWidget);

    await submit(tester);
    await typeCode(tester);
    // The server refused ref-2: back at the form, which goes through again.
    expect(find.text('Please verify your WhatsApp number again.'), findsOneWidget);
    await submit(tester);
    await typeCode(tester);

    expect(api.posts['auth/register/finish']!.last['reference'], 'ref-3');
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('a number already registered is said on the form, not the verify step', (tester) async {
    final api = _FakeApi(
      method: 'whatsapp',
      registerError: ApiError('VALIDATION_FAILED', 'The given data was invalid.', 422, {
        'phone': ['This WhatsApp number is already registered.'],
      }),
    );
    await open(tester, api);
    await fillAccount(tester);
    await tester.tap(find.text('GLPS ANANDAPURAM'));
    await tester.pumpAndSettle();

    await submit(tester);

    expect(find.text('Verify your WhatsApp number'), findsNothing);
    expect(find.text('This WhatsApp number is already registered.'), findsOneWidget);
  });

  testWidgets('only the number shows until it is known to be free', (tester) async {
    final api = _FakeApi();
    await open(tester, api);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Create my account'), findsNothing);

    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.pumpAndSettle();
    expect(api.posts['auth/register/check'], [
      {'phone': '9847012345', 'reference': null},
    ]);
    expect(find.text('Create my account'), findsOneWidget);

    // Another number is asked about afresh.
    await tester.enterText(find.byType(TextField).first, '98470');
    await tester.pumpAndSettle();
    expect(find.text('Create my account'), findsNothing);
  });

  testWidgets('a number in use is said at once, and nothing else shows', (tester) async {
    final api = _FakeApi()..check = {'status': 'registered', 'details': null};
    await open(tester, api);

    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.pumpAndSettle();

    expect(find.text('This number is already in use. Log in, or use another number.'), findsOneWidget);
    expect(find.text('Create my account'), findsNothing);
  });

  testWidgets('a failed check does not stop a sign-up', (tester) async {
    final api = _FakeApi()..checkFails = true;
    await open(tester, api);

    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.pumpAndSettle();

    expect(find.text('Create my account'), findsOneWidget);
  });

  testWidgets('an unfinished sign-up is filled in, all but the password', (tester) async {
    final api = _FakeApi(method: 'otp')
      ..check = {
        'status': 'pending',
        'details': {
          'name': 'RAJAN', 'student_name': 'ANU', 'gender': 'female', 'dob': null, 'grade_id': 4,
          'district_id': 8, 'sub_district_id': 81, 'school_id': 501, 'school_name_other': null,
        },
      };
    await open(tester, api);
    await tester.enterText(find.byType(TextField), '9847012345');
    await tester.pumpAndSettle();

    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('RAJAN'), findsOneWidget);
    expect(find.text('ANU'), findsOneWidget);
    expect(find.text('GLPS ANANDAPURAM'), findsOneWidget);

    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.at(2)).controller!.text, isEmpty);
    expect(tester.widget<TextField>(fields.at(2)).focusNode!.hasFocus, isTrue);

    await tester.enterText(fields.at(2), 'secret1');
    await tester.enterText(fields.at(3), 'secret1');
    await submit(tester);

    expect(api.saved, containsPair('student_name', 'ANU'));
    expect(api.saved, containsPair('grade_id', 4));
    expect(api.saved, containsPair('school_id', 501));

    // This phone now holds the reference that brings the details back.
    final kept = (await SharedPreferences.getInstance()).getStringList('sq.signup');
    expect(kept, ['9847012345', 'ref-1']);
  });
}
