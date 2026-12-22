import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hywill/api/api_client.dart';
import 'package:hywill/models/models.dart';
import 'package:hywill/router.dart';
import 'package:hywill/services/notification_target.dart';
import 'package:hywill/state/auth_store.dart';

/// Every key the backend's `PushDestination` can send.
const _screens = {
  'notifications': '/app/notifications',
  'home': '/app',
  'daily_quiz': '/app/play?daily=1',
  'random_quiz': '/app/play',
  'timed_quiz': '/app/timed',
  'photo_quiz': '/app/play?type=image_identify',
  'new_questions': '/app/play?new=1',
  'smart_revision': '/app/play?fix_it=1',
  'question_group': '/app/quizzes/12',
  'quizzes': '/app/quizzes',
  'practice': '/app/practice',
  'journey': '/app/journey',
  'leaderboards': '/app/leaderboards',
  'certificate': '/app?certificate=1',
  'badges': '/app/rewards',
  'progress': '/app/progress',
  'subscription': '/app/subscription',
  'help_desk': '/app/help/12',
  'profile': '/app/profile',
  'tutorial': '/app/tutorial',
};

Map<String, dynamic> _child(int id, String name) => {'id': id, 'name': name};

class _FakeApi extends ApiClient {
  _FakeApi() : super(tokenProvider: () => 't');

  final calls = <String>[];
  bool offline = false;

  @override
  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) async {
    if (offline) throw ApiError('NETWORK_ERROR', 'offline', 0);
    calls.add(path);
    final id = int.parse(path.split('/')[1]);
    return {'token': 't$id', 'student': _child(id, id == 2 ? 'Anu' : 'Binu')};
  }

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool anonymous = false}) async {
    calls.add(path);
    return _account;
  }

  static final _account = {
    'id': 1,
    'name': 'Parent',
    'students': [_child(1, 'Binu'), _child(2, 'Anu')],
  };
}

void main() {
  late AuthStore auth;
  late _FakeApi api;
  late GoRouter router;
  late NotificationOpener opener;
  late List<String> said;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    auth = AuthStore(await SharedPreferences.getInstance());
    auth.setSession(
      token: 't1',
      user: Account.fromJson(_FakeApi._account),
      student: Student.fromJson(_child(1, 'Binu')),
    );
    api = _FakeApi();
    said = [];
  });

  test('every destination is a screen this app has', () {
    final real = buildRouter(auth);
    for (final MapEntry(key: key, value: path) in _screens.entries) {
      final target = NotificationTarget(destination: key, destinationId: '12');
      expect(target.path, path, reason: key);
      expect(real.configuration.findMatch(Uri.parse(path)).isError, isFalse, reason: key);
    }
  });

  test('anything it does not know opens the inbox', () {
    String path(Map<String, dynamic> data) => NotificationTarget.fromPush(data).path;

    expect(path({}), '/app/notifications');
    expect(path({'destination': 'space_race'}), '/app/notifications');
    expect(path({'destination': 'https://example.com'}), '/app/notifications');
    expect(path({'destination': 'question_group', 'destination_id': '../x'}), '/app/quizzes');
    expect(path({'destination': 'help_desk'}), '/app/help');
  });

  test('push data is all strings, inbox rows are not', () {
    expect(NotificationTarget.fromPush({'student_ids': '3,5'}).studentIds, [3, 5]);
    expect(NotificationTarget.fromPush({'student_ids': ''}).studentIds, isEmpty);

    AppNotification row(Map<String, dynamic> more) =>
        AppNotification.fromJson({'id': 'n1', 'type': 'x', 'created_at': '', ...more});

    final group = NotificationTarget.fromInbox(
        row({'destination': 'question_group', 'destination_id': 12, 'student_ids': [3, 5]}));
    expect(group.path, '/app/quizzes/12');
    expect(group.studentIds, [3, 5]);

    // A server that does not send destinations yet.
    final reply = NotificationTarget.fromInbox(row({'support_ticket_id': 7, 'student_id': 2}));
    expect(reply.path, '/app/help/7');
    expect(reply.studentIds, [2]);
    expect(NotificationTarget.fromInbox(row({})).path, '/app/notifications');
  });

  group('opening', () {
    Future<void> pump(WidgetTester tester, {String at = '/app'}) async {
      Widget page(GoRouterState s) => Scaffold(body: Text('${s.uri}'));
      router = GoRouter(initialLocation: at, routes: [
        for (final path in {for (final p in _screens.values) Uri.parse(p).path})
          GoRoute(path: path, builder: (_, s) => page(s)),
      ]);
      opener = NotificationOpener(router: router, auth: auth, service: AuthService(api, auth), say: said.add);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }

    Future<void> open(WidgetTester tester, String to, [List<int> students = const []]) async {
      await opener.open(NotificationTarget(destination: to, destinationId: '12', studentIds: students));
      await tester.pumpAndSettle();
    }

    testWidgets('goes there, and Back returns', (tester) async {
      await pump(tester);
      await open(tester, 'daily_quiz');
      expect(find.text('/app/play?daily=1'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('the certificate opens with the home screen already showing', (tester) async {
      await pump(tester);
      await open(tester, 'certificate');
      expect(find.text('/app?certificate=1'), findsOneWidget);
    });

    testWidgets('a screen already open is not opened twice', (tester) async {
      await pump(tester);
      await open(tester, 'daily_quiz');
      await open(tester, 'daily_quiz');
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('one quiz replaces another rather than covering it', (tester) async {
      await pump(tester);
      await open(tester, 'random_quiz');
      await open(tester, 'daily_quiz');
      expect(find.text('/app/play?daily=1'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/app'), findsOneWidget);
    });

    testWidgets('stays with the child who is answering when it is about them too', (tester) async {
      await pump(tester);
      await open(tester, 'daily_quiz', [2, 1]);
      expect(auth.student?.id, 1);
      expect(api.calls, isEmpty);
      expect(said, isEmpty);
    });

    testWidgets('switches to a sibling it is about, and says so', (tester) async {
      await pump(tester);
      await open(tester, 'daily_quiz', [2]);
      expect(auth.student?.id, 2);
      expect(api.calls, ['students/2/token', 'auth/me']);
      expect(said, ['Now answering as Anu']);
      expect(find.text('/app/play?daily=1'), findsOneWidget);
    });

    testWidgets('never opens a quiz under the wrong name', (tester) async {
      api.offline = true;
      await pump(tester);
      await open(tester, 'daily_quiz', [2]);
      expect(auth.student?.id, 1);
      expect(find.text('/app/notifications'), findsOneWidget);
    });

    testWidgets('a child who is not on this account is ignored', (tester) async {
      await pump(tester);
      await open(tester, 'leaderboards', [99]);
      expect(auth.student?.id, 1);
      expect(api.calls, isEmpty);
      expect(find.text('/app/leaderboards'), findsOneWidget);
    });

    testWidgets('signed out, nothing opens', (tester) async {
      auth.clear();
      await pump(tester);
      await open(tester, 'daily_quiz');
      expect(find.text('/app'), findsOneWidget);
    });
  });
}
