import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../state/auth_store.dart';

/// What this account's plan includes, and where to send a child who taps
/// something it does not - the twin of `useFeatures()`.
///
/// The list comes from `auth/me` (`Account.features`). It only decides where
/// the lock is DRAWN; the server refuses a locked feature with FEATURE_LOCKED
/// whatever the app shows. An account with no list reads as "everything open".
class Features {
  Features(this.store);
  final AuthStore store;

  List<String>? get list => store.account?.features;

  bool has(String feature) => list == null || list!.contains(feature);

  /// Where a locked tile goes: the plans page, told what was tapped.
  static String unlockPath(String feature) => '/app/subscription?unlock=$feature';

  /// Follows a FEATURE_LOCKED refusal to the plans page, as the route guard
  /// would have. True when it did, so the caller skips its own error state.
  ///
  /// The guard judges by the cached account; this catches a plan that lapsed
  /// while the screen was open, or since the account was last read.
  static bool followLock(BuildContext context, Object error) {
    final feature = error is ApiError && error.code == 'FEATURE_LOCKED' ? error.feature : null;
    if (feature == null || !context.mounted) return false;
    context.go(unlockPath(feature));
    return true;
  }

  /// `to` for a tile: its own destination, or the plans page when locked.
  String linkFor(String feature, String to) => has(feature) ? to : unlockPath(feature);

  /// The features a feed request uses - the same rule as FeedController.
  static List<String> forFeed({bool timed = false, String? type, int? subjectId}) {
    final needed = <String>[];
    if (timed) needed.add(Feature.timedQuiz);
    if (type != null && type.isNotEmpty) {
      needed.add(type == QuestionType.imageIdentify ? Feature.photoQuiz : Feature.typeQuiz);
    }
    if (subjectId != null && subjectId > 0) needed.add(Feature.subjectPractice);
    return needed.isEmpty ? [Feature.randomQuiz] : needed;
  }

  /// What `/app/play` needs, read from its query.
  static List<String> forPlay(Map<String, String> q) {
    if ((q['group_id'] ?? '').isNotEmpty) return const [];
    if (q['daily'] == '1') return const [Feature.dailyQuiz];
    // A replay and the new questions both belong to the journey map.
    if ((q['level'] ?? '').isNotEmpty || q['new'] == '1') return const [Feature.journey];
    if (q['fix_it'] == '1') return const [Feature.review];

    return forFeed(
      timed: q['timed'] == '1',
      type: q['type'],
      subjectId: int.tryParse(q['subject_id'] ?? ''),
    );
  }

  /// The first of these the plan does not include, or null when all are open.
  String? firstLocked(List<String> needed) {
    for (final f in needed) {
      if (!has(f)) return f;
    }
    return null;
  }

  static String label(String feature) => Feature.labels[feature] ?? feature;
}
