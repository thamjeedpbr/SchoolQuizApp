import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../router.dart';
import '../state/auth_store.dart';

/// Where a notification leads (the web app's `utils/notificationDestination`).
///
/// The backend sends a stable key and, for some, an id - never a URL (see
/// `App\Enums\PushDestination` there). Which screen that is, is decided here.
class NotificationTarget {
  const NotificationTarget({this.destination, this.destinationId, this.studentIds = const [], this.notificationId});

  final String? destination;
  final String? destinationId;

  /// The children it is about. Empty means the whole family.
  final List<int> studentIds;

  /// The inbox row, so opening it counts as reading it.
  final String? notificationId;

  /// From a push, whose data is all strings: `student_ids` is "3,5".
  factory NotificationTarget.fromPush(Map<String, dynamic> data) => NotificationTarget(
        destination: _text(data['destination']),
        destinationId: _text(data['destination_id']),
        studentIds: [
          for (final id in (_text(data['student_ids']) ?? '').split(',')) ?int.tryParse(id),
        ],
        notificationId: _text(data['notification_id']),
      );

  /// From a row in the inbox, which marks itself read. A server from before
  /// destinations still says which help desk thread a reply belongs to.
  factory NotificationTarget.fromInbox(AppNotification item) {
    final ticket = item.supportTicketId;
    if (item.destination == null && ticket != null) {
      return NotificationTarget(
        destination: 'help_desk',
        destinationId: '$ticket',
        studentIds: [?item.studentId],
      );
    }
    return NotificationTarget(
      destination: item.destination,
      destinationId: item.destinationId,
      studentIds: item.studentIds,
    );
  }

  static String? _text(Object? value) => value is String && value.isNotEmpty ? value : null;

  /// Where a key this version does not know leads: the message is there to read.
  static const inbox = '/app/notifications';

  static const _paths = {
    'notifications': inbox,
    'home': '/app',
    'daily_quiz': '/app/play?daily=1',
    'random_quiz': '/app/play',
    'timed_quiz': '/app/timed',
    'photo_quiz': '/app/play?type=image_identify',
    'new_questions': '/app/play?new=1',
    'smart_revision': '/app/play?fix_it=1',
    'quizzes': '/app/quizzes',
    'practice': '/app/practice',
    'journey': '/app/journey',
    'leaderboards': '/app/leaderboards',
    'certificate': '/app?certificate=1',
    'badges': '/app/rewards',
    'progress': '/app/progress',
    'subscription': '/app/subscription',
    'profile': '/app/profile',
    'tutorial': '/app/tutorial',
  };

  String get path {
    final id = int.tryParse(destinationId ?? '');
    return switch (destination) {
      'question_group' => id == null ? '/app/quizzes' : '/app/quizzes/$id',
      'help_desk' => id == null ? '/app/help' : '/app/help/$id',
      _ => _paths[destination] ?? inbox,
    };
  }
}

/// Opens what a notification is about: from a push, or from its inbox row.
///
/// The phone belongs to the ACCOUNT and a quiz to a child. A notification about
/// the child who is answering now, or about nobody in particular, changes
/// nothing; one about a sibling switches to them first and says so.
class NotificationOpener {
  NotificationOpener({required this.router, required this.auth, required this.service, required this.say});

  final GoRouter router;
  final AuthStore auth;
  final AuthService service;

  /// Shows one short line over the app.
  final void Function(String text) say;

  Future<void> open(NotificationTarget target) async {
    if (!auth.isSignedIn) return;

    final child = await _childFor(target.studentIds);
    if (child != null) {
      try {
        final student = await service.switchStudent(child);
        // The feature list is the child's own; the router waits for this one.
        auth.trackRefresh(service.refreshAccount().then((_) {}, onError: (_) {}));
        say('Now answering as ${student.name}');
      } catch (_) {
        // Not somebody else's quiz under the wrong name: the message itself.
        say('We could not switch student. Try again.');
        return _go(NotificationTarget.inbox);
      }
    }

    _go(target.path);
  }

  /// The child to switch to, or null to stay as we are.
  Future<int?> _childFor(List<int> ids) async {
    if (ids.isEmpty || ids.contains(auth.student?.id)) return null;

    int? onAccount() => ids.where((id) => auth.students.any((s) => s.id == id)).firstOrNull;

    // A child added on another device may not be in the cached account yet.
    if (onAccount() == null) await auth.settled();

    return onAccount();
  }

  void _go(String path) {
    final here = router.state.uri;
    if (here.toString() == path) return;

    final to = Uri.parse(path).path;
    if (isTab(to)) {
      router.go(path);
    } else if (to == '/app/play' && here.path == to) {
      // One quiz at a time: a timed one must not run on underneath.
      router.pushReplacement(path);
    } else {
      router.push(path);
    }
  }
}
