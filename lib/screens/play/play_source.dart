// The play loop's three sources - ports of `useFeed.ts`, `useGroupFeed.ts` and
// `useDailyQuiz.ts`.
//
// All three expose the same shape (question, result, loading, submitting,
// error, exhausted, locked, answered, correct, loadNext, submit), so the play
// screen renders any of them without knowing which is running. The server
// decides everything that matters - which question comes next, whether the
// answer was right, what it was worth. Nothing here scores anything.

import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../services/latest_daily_quiz.dart';

/// How far through a set: answers given, out of how many it holds.
typedef SetPosition = ({int done, int total});

abstract class PlaySource extends ChangeNotifier {
  PlaySource(this.api);

  final ApiClient api;

  FeedQuestion? question;
  AnswerResult? result;
  bool loading = false;
  bool submitting = false;
  String? error;

  /// The error's code, when there is one - SUBSCRIPTION_REQUIRED (a lapsed
  /// family's used-up daily allowance) gets a way to the plans page.
  String? errorCode;

  /// The pool / set is empty - a friendlier state than an error.
  bool exhausted = false;

  /// FEATURE_LOCKED: the plan does not include this way to play.
  String? locked;
  String? nextReviewAt;

  /// Answered this sitting.
  int answered = 0;
  int correct = 0;

  /// Started when a question appears, so the app can report how long it took.
  DateTime _shownAt = DateTime.now();

  bool _disposed = false;

  /// The set's own length, for the header. Null for the endless feed.
  SetPosition? get position => null;

  Future<void> loadNext(int? subjectId, String? type);
  Future<void> submit(AnswerPayload answer);

  int get _elapsedMs => DateTime.now().difference(_shownAt).inMilliseconds.clamp(0, 1 << 31);

  void _markShown() => _shownAt = DateTime.now();

  void _setError(Object e, String fallback) {
    error = e is ApiError ? e.message : fallback;
    errorCode = e is ApiError ? e.code : null;
  }

  void _clearError() {
    error = null;
    errorCode = null;
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// `useFeed` - the endless feed, one question at a time.
class FeedSource extends PlaySource {
  FeedSource(super.api, {this.timed = false, this.level, this.fixIt = false, this.newOnly = false, this.examCategoryId, this.difficulty});

  final bool timed;
  final int? level;
  final bool fixIt;

  /// Only recently added questions this child has not tried.
  final bool newOnly;

  /// Chosen on the Timed Quiz setup screen.
  final int? examCategoryId;
  final String? difficulty;

  // Kept so the retry after a SERVE_EXPIRED asks for the same thing.
  int? _lastSubjectId;
  String? _lastType;

  @override
  Future<void> loadNext(int? subjectId, String? type) async {
    _lastSubjectId = subjectId;
    _lastType = type;

    loading = true;
    _clearError();
    exhausted = false;
    result = null;
    notifyListeners();

    try {
      final data = await api.get('feed/next', query: {
        'subject_id': subjectId,
        'type': type,
        'exam_category_id': examCategoryId,
        'difficulty': difficulty,
        // Timed is counted on the device, but the server locks it separately.
        'mode': timed ? 'timed' : null,
        // Replay, Smart Revision and new questions: sent on every request, stored nowhere.
        'level': level,
        'fix_it': fixIt ? 1 : null,
        'new': newOnly ? 1 : null,
      });

      final list = data is List ? data.map(asMap).whereType<Map<String, dynamic>>().toList() : const <Map<String, dynamic>>[];
      question = list.isEmpty ? null : FeedQuestion.fromJson(list.first);
      _markShown();

      if (question == null) exhausted = true;
    } on ApiError catch (e) {
      if (e.code == 'NO_QUESTIONS_AVAILABLE') {
        // Not a failure - everything available has been cleared.
        exhausted = true;
        question = null;
      } else if (e.code == 'FEATURE_LOCKED') {
        locked = e.feature ?? Feature.randomQuiz;
      } else {
        _setError(e, 'Could not load the next question.');
      }
    } catch (e) {
      _setError(e, 'Could not load the next question.');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  @override
  Future<void> submit(AnswerPayload answer) async {
    final q = question;
    if (q == null || submitting) return;

    submitting = true;
    _clearError();
    notifyListeners();

    try {
      final data = await api.post('answers', body: {
        'question_id': q.id,
        'answer': answer,
        // Analytics only; the server clamps it to the window it observed.
        'time_taken_ms': _elapsedMs,
      });
      final r = AnswerResult.fromJson(asMap(data) ?? const {});
      result = r;

      answered += 1;
      if (r.isCorrect) correct += 1;
      nextReviewAt = r.nextReviewAt;
    } on ApiError catch (e) {
      if (e.code == 'SERVE_EXPIRED') {
        submitting = false;
        await loadNext(_lastSubjectId, _lastType);
        error = 'That question timed out. Here is a fresh one.';
        errorCode = null;
      } else {
        _setError(e, 'Could not send your answer.');
      }
    } catch (e) {
      _setError(e, 'Could not send your answer.');
    } finally {
      submitting = false;
      notifyListeners();
    }
  }
}

/// `useGroupFeed` - one curated set, fetched once and walked in order.
///
/// A special day comes five at a time (`?sets=1`): when the five run out it is
/// fetched again, so [group] holds the new report and the next five wait in the
/// queue - [exhausted] stays true until [loadNext] starts them.
class GroupFeedSource extends PlaySource {
  GroupFeedSource(super.api, this.groupId);

  final int groupId;
  QuestionGroupDetail? group;
  final List<FeedQuestion> _queue = [];

  /// Answered since the group was last fetched - its own counts have the rest.
  int _sinceLoad = 0;

  /// The five being played on a special day, the whole group otherwise.
  /// Counts earlier sittings either way.
  @override
  SetPosition get position {
    final g = group;
    // Between sets: the whole day, not the next five that have not begun.
    final report = g?.report;
    if (exhausted && report != null) return (done: report.attended, total: report.total);

    var before = g?.progress.answered ?? 0;
    var total = g?.progress.total ?? 0;

    if (g != null && g.sets.isNotEmpty) {
      // Every question attended: these are the missed ones, a set of their own.
      final set = g.sets.where((s) => s.number == g.currentSet).firstOrNull;
      before = set?.attended ?? 0;
      total = set?.total ?? g.questions.length;
    }

    final done = before + _sinceLoad;
    return (done: done > total ? total : done, total: total);
  }

  Future<void> _fetch() async {
    final g = QuestionGroupDetail.fromJson(asMap(await api.get('question-groups/$groupId?sets=1')) ?? const {});
    group = g;
    _queue
      ..clear()
      ..addAll(g.questions);
    _sinceLoad = 0;
  }

  Future<void> _load() async {
    loading = true;
    _clearError();
    notifyListeners();

    try {
      await _fetch();
      _take();
    } on ApiError catch (e) {
      if (e.code == 'FEATURE_LOCKED') {
        locked = e.feature ?? Feature.groupQuiz;
      } else {
        _setError(e, 'Could not open this set.');
      }
      question = null;
    } catch (e) {
      _setError(e, 'Could not open this set.');
      question = null;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void _take() {
    question = _queue.isEmpty ? null : _queue.removeAt(0);
    _markShown();
    exhausted = question == null;
  }

  /// Arguments ignored on purpose: a group's questions are chosen by whoever
  /// built it.
  @override
  Future<void> loadNext(int? subjectId, String? type) async {
    final shown = result;
    result = null;
    _clearError();

    if (group == null) {
      await _load();
      return;
    }

    // The last of the five: fetch where that leaves the day before saying so.
    if (group!.sets.isNotEmpty && _queue.isEmpty && !exhausted) {
      loading = true;
      notifyListeners();
      try {
        await _fetch();
        question = null;
        exhausted = true;
      } catch (e) {
        // The verdict goes back up, so "Next question" tries again - an
        // answered question must not come back asking to be answered.
        result = shown;
        _setError(e, 'Could not open the next questions.');
      } finally {
        loading = false;
        notifyListeners();
      }
      return;
    }

    _take();
    notifyListeners();
  }

  @override
  Future<void> submit(AnswerPayload answer) async {
    final q = question;
    if (q == null || submitting) return;

    submitting = true;
    _clearError();
    notifyListeners();

    try {
      final data = await api.post('answers', body: {
        'question_id': q.id,
        'answer': answer,
        'time_taken_ms': _elapsedMs,
      });
      final r = AnswerResult.fromJson(asMap(data) ?? const {});
      result = r;

      answered += 1;
      _sinceLoad += 1;
      if (r.isCorrect) correct += 1;
      nextReviewAt = r.nextReviewAt;
    } on ApiError catch (e) {
      if (e.code == 'SERVE_EXPIRED') {
        // Re-opening re-reserves whatever is still outstanding.
        submitting = false;
        await _load();
        error = 'That took a while — picking up where you left off.';
        errorCode = null;
      } else {
        _setError(e, 'Could not send your answer.');
      }
    } catch (e) {
      _setError(e, 'Could not send your answer.');
    } finally {
      submitting = false;
      notifyListeners();
    }
  }
}

/// `useDailyQuiz` - today's fixed set, each question answered once.
class DailyQuizSource extends PlaySource {
  DailyQuizSource(super.api);

  DailyQuiz? quiz;

  /// No quiz today at all: no class set, or nothing in the bank for it.
  bool unavailable = false;
  final List<FeedQuestion> _queue = [];

  @override
  SetPosition get position {
    final total = quiz?.total ?? 0;
    final done = quiz?.answered ?? 0;
    return (done: done > total ? total : done, total: total);
  }

  Future<void> _load() async {
    loading = true;
    _clearError();
    unavailable = false;
    notifyListeners();

    try {
      final q = DailyQuiz.fromJson(asMap(await api.get('daily-quiz')) ?? const {});
      quiz = q;
      latestDailyQuiz.value = q;
      _queue
        ..clear()
        ..addAll(q.questions ?? const []);
      _take();
    } on ApiError catch (e) {
      if (e.code == 'NO_DAILY_QUIZ') {
        unavailable = true;
      } else if (e.code == 'FEATURE_LOCKED') {
        locked = e.feature ?? Feature.dailyQuiz;
      } else {
        _setError(e, 'Could not open today’s quiz.');
      }
      question = null;
    } catch (e) {
      _setError(e, 'Could not open today’s quiz.');
      question = null;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Ask quietly whether a new day's set has opened, and start it if so.
  ///
  /// Called when the countdown reaches zero. No loading state and no error: the
  /// finished card stays up until there is something to replace it with, and
  /// the server - not this phone's clock - says when the day has turned.
  Future<bool> openNextDay() async {
    try {
      final next = DailyQuiz.fromJson(asMap(await api.get('daily-quiz')) ?? const {});
      if (_disposed || next.date.isEmpty || next.date == quiz?.date) return false;

      quiz = next;
      latestDailyQuiz.value = next;
      _queue
        ..clear()
        ..addAll(next.questions ?? const []);
      result = null;
      _take();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _take() {
    question = _queue.isEmpty ? null : _queue.removeAt(0);
    _markShown();
    exhausted = question == null && !unavailable;
  }

  @override
  Future<void> loadNext(int? subjectId, String? type) async {
    result = null;
    _clearError();

    if (quiz == null) {
      await _load();
      return;
    }

    _take();
    notifyListeners();
  }

  @override
  Future<void> submit(AnswerPayload answer) async {
    final q = question;
    if (q == null || submitting) return;

    submitting = true;
    _clearError();
    notifyListeners();

    try {
      final data = await api.post('daily-quiz/answers', body: {
        'question_id': q.id,
        'answer': answer,
        'time_taken_ms': _elapsedMs,
      });
      final response = DailyQuizAnswerResult.fromJson(asMap(data) ?? const {});
      result = response.answer;

      // Keep the questions already held; the answer response has none.
      final d = response.dailyQuiz;
      quiz = DailyQuiz(
        id: d.id,
        date: d.date,
        total: d.total,
        answered: d.answered,
        correct: d.correct,
        pointsEarned: d.pointsEarned,
        pointsMultiplier: d.pointsMultiplier,
        isComplete: d.isComplete,
        nextQuizAt: d.nextQuizAt,
        questions: quiz?.questions,
      );
      latestDailyQuiz.value = quiz;

      answered += 1;
      if (response.answer.isCorrect) correct += 1;
    } on ApiError catch (e) {
      if (e.code == 'DAILY_QUIZ_ALREADY_ANSWERED' || e.code == 'NOT_IN_DAILY_QUIZ') {
        // Answered on another device, or the day rolled over.
        final message = e.code == 'NOT_IN_DAILY_QUIZ'
            ? 'A new day has started — here is today’s quiz.'
            : 'You already answered that one — here is the next.';
        quiz = null;
        submitting = false;
        await _load();
        error = message;
        errorCode = null;
      } else {
        _setError(e, 'Could not send your answer.');
      }
    } catch (e) {
      _setError(e, 'Could not send your answer.');
    } finally {
      submitting = false;
      notifyListeners();
    }
  }
}
