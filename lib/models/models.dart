// The API contract, mirrored from the web app's `shared/types/api.ts`, which in
// turn mirrors the Laravel backend. When the backend changes, this file is the
// one place to change.
//
// Every factory is forgiving: a missing number reads as 0, a missing list as
// empty. A screen that crashes because a counter arrived as null is worse than
// one that shows 0.

import 'package:intl/intl.dart';

// ---------------------------------------------------------------------------
// Parsing helpers
// ---------------------------------------------------------------------------

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

int? asIntOrNull(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

bool asBool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == '1' || v.toLowerCase() == 'true';
  return fallback;
}

String? asStr(Object? v) => v == null ? null : '$v';

Map<String, dynamic>? asMap(Object? v) => v is Map<String, dynamic> ? v : (v is Map ? Map<String, dynamic>.from(v) : null);

List<T> asList<T>(Object? v, T Function(Map<String, dynamic>) f) {
  if (v is! List) return <T>[];
  return v.map(asMap).whereType<Map<String, dynamic>>().map(f).toList();
}

List<String> asStrList(Object? v) => v is List ? v.map((e) => '$e').toList() : <String>[];

// ---------------------------------------------------------------------------
// Domain
// ---------------------------------------------------------------------------

/// Everything a plan can include, mirroring the backend's `App\Enums\Feature`.
abstract final class Feature {
  static const dailyQuiz = 'daily_quiz';
  static const randomQuiz = 'random_quiz';
  static const timedQuiz = 'timed_quiz';
  static const photoQuiz = 'photo_quiz';
  static const typeQuiz = 'type_quiz';
  static const subjectPractice = 'subject_practice';
  static const groupQuiz = 'group_quiz';
  static const readAndAnswer = 'read_and_answer';
  static const watchAndAnswer = 'watch_and_answer';
  static const premiumQuestions = 'premium_questions';
  static const review = 'review';
  static const progressStats = 'progress_stats';
  static const journey = 'journey';
  static const badges = 'badges';
  static const leaderboards = 'leaderboards';
  static const toppers = 'toppers';
  static const dailyReward = 'daily_reward';

  static const labels = <String, String>{
    dailyQuiz: 'Daily Quiz',
    randomQuiz: 'Random Quiz',
    timedQuiz: 'Timed Quiz',
    photoQuiz: 'Photo Quiz',
    typeQuiz: 'Quiz by type',
    subjectPractice: 'Subject practice',
    groupQuiz: 'Quiz sets',
    readAndAnswer: 'Read & Answer',
    watchAndAnswer: 'Watch & Answer',
    premiumQuestions: 'Premium questions',
    review: 'Revision',
    progressStats: 'Progress',
    journey: 'Journey map',
    badges: 'Badges',
    leaderboards: 'Leaderboards',
    toppers: 'Toppers',
    dailyReward: 'Daily reward',
  };

  static bool isFeature(Object? v) => v is String && labels.containsKey(v);
}

/// `mcq` | `true_false` | `image_identify` | `match` | `fill_blank`
abstract final class QuestionType {
  static const mcq = 'mcq';
  static const trueFalse = 'true_false';
  static const imageIdentify = 'image_identify';
  static const match = 'match';
  static const fillBlank = 'fill_blank';
}

class Grade {
  Grade({required this.id, required this.number, required this.name});
  final int id;
  final int number;
  final String name;

  factory Grade.fromJson(Map<String, dynamic> j) =>
      Grade(id: asInt(j['id']), number: asInt(j['number']), name: asStr(j['name']) ?? '');

  Map<String, dynamic> toJson() => {'id': id, 'number': number, 'name': name};
}

class Subject {
  Subject({
    required this.id,
    required this.code,
    required this.name,
    this.iconUrl,
    this.icon,
    this.order = 0,
    this.isActive = true,
  });

  final int id;
  final String code;
  final String name;

  /// The uploaded picture, or null - the FIRST thing to draw for a subject.
  final String? iconUrl;

  /// A short text mark - an emoji.
  final String? icon;
  final int order;
  final bool isActive;

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        iconUrl: asStr(j['icon_url']),
        icon: asStr(j['icon']),
        order: asInt(j['order']),
        isActive: asBool(j['is_active'], true),
      );
}

/// A promotional card on the home screen, from `GET banners`.
class Banner {
  Banner({
    required this.id,
    this.tag,
    required this.title,
    this.subtitle,
    this.ctaLabel,
    this.linkUrl,
    this.layout = 'card',
    this.imageUrl,
    this.tapAnimation,
  });

  final int id;
  final String? tag;
  final String title;
  final String? subtitle;
  final String? ctaLabel;

  /// An in-app path ("/app/play") or a full external URL. Null = not tappable.
  final String? linkUrl;

  /// `card` | `image`
  final String layout;
  final String? imageUrl;

  /// The animation a tap plays, by name. One we do not know plays nothing.
  final String? tapAnimation;

  factory Banner.fromJson(Map<String, dynamic> j) => Banner(
        id: asInt(j['id']),
        tag: asStr(j['tag']),
        title: asStr(j['title']) ?? '',
        subtitle: asStr(j['subtitle']),
        ctaLabel: asStr(j['cta_label']),
        linkUrl: asStr(j['link_url']),
        layout: asStr(j['layout']) ?? 'card',
        imageUrl: asStr(j['image_url']),
        tapAnimation: asStr(j['tap_animation']),
      );
}

class ExamCategory {
  ExamCategory({
    required this.id,
    required this.code,
    required this.name,
    this.shortName,
    this.description,
    this.isPublished = true,
    this.grades,
  });

  final int id;
  final String code;
  final String name;
  final String? shortName;
  final String? description;
  final bool isPublished;
  final List<Grade>? grades;

  factory ExamCategory.fromJson(Map<String, dynamic> j) => ExamCategory(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        shortName: asStr(j['short_name']),
        description: asStr(j['description']),
        isPublished: asBool(j['is_published'], true),
        grades: j['grades'] is List ? asList(j['grades'], Grade.fromJson) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'short_name': shortName,
        'description': description,
        'is_published': isPublished,
        if (grades != null) 'grades': grades!.map((g) => g.toJson()).toList(),
      };
}

/// A place name as the API returns it - both languages, resolved by the client.
class GeoRef {
  GeoRef({required this.id, required this.nameEn, this.nameMl});
  final int id;
  final String nameEn;
  final String? nameMl;

  factory GeoRef.fromJson(Map<String, dynamic> j) =>
      GeoRef(id: asInt(j['id']), nameEn: asStr(j['name_en']) ?? '', nameMl: asStr(j['name_ml']));

  Map<String, dynamic> toJson() => {'id': id, 'name_en': nameEn, 'name_ml': nameMl};
}

class School {
  School({
    required this.id,
    required this.code,
    required this.nameEn,
    this.nameMl,
    required this.displayName,
    this.place,
    this.pincode,
    this.category,
    this.management,
    this.district,
    this.subDistrict,
  });

  final int id;
  final String code;
  final String nameEn;
  final String? nameMl;

  /// "Name (CODE)" - what the dropdown shows when two schools share a name.
  final String displayName;
  final String? place;
  final String? pincode;
  final String? category;
  final String? management;
  final GeoRef? district;
  final GeoRef? subDistrict;

  factory School.fromJson(Map<String, dynamic> j) => School(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        nameEn: asStr(j['name_en']) ?? '',
        nameMl: asStr(j['name_ml']),
        displayName: asStr(j['display_name']) ?? asStr(j['name_en']) ?? '',
        place: asStr(j['place']),
        pincode: asStr(j['pincode']),
        category: asStr(j['category']),
        management: asStr(j['management']),
        district: asMap(j['district']) == null ? null : GeoRef.fromJson(asMap(j['district'])!),
        subDistrict: asMap(j['sub_district']) == null ? null : GeoRef.fromJson(asMap(j['sub_district'])!),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name_en': nameEn,
        'name_ml': nameMl,
        'display_name': displayName,
        'place': place,
        'pincode': pincode,
        'category': category,
        'management': management,
        if (district != null) 'district': district!.toJson(),
        if (subDistrict != null) 'sub_district': subDistrict!.toJson(),
      };
}

/// A state, district or sub-district from `/catalog`.
class GeoOption {
  GeoOption({required this.id, required this.code, required this.nameEn, this.nameMl});
  final int id;
  final String code;
  final String nameEn;
  final String? nameMl;

  factory GeoOption.fromJson(Map<String, dynamic> j) => GeoOption(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        nameEn: asStr(j['name_en']) ?? '',
        nameMl: asStr(j['name_ml']),
      );
}

class MediumOption {
  MediumOption({required this.value, required this.label, required this.nativeLabel});
  final String value;
  final String label;
  final String nativeLabel;

  factory MediumOption.fromJson(Map<String, dynamic> j) => MediumOption(
        value: asStr(j['value']) ?? '',
        label: asStr(j['label']) ?? '',
        nativeLabel: asStr(j['native_label']) ?? '',
      );
}

class Account {
  Account({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.status = 'active',
    this.students,
    this.features,
    this.studentSlots,
    this.studentSlotsFree,
    this.profileMissing,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String status;
  final List<Student>? students;

  /// What this account may use right now. Null = unknown (treat as open).
  final List<String>? features;

  /// How many students the plan allows, and how many are free. Null on an
  /// older cached account - treat that as room left; the server still refuses
  /// with STUDENT_LIMIT_REACHED.
  final int? studentSlots;
  final int? studentSlotsFree;

  /// What sign-up asks for today that this older account lacks: `['phone']`
  /// or `[]`. Null = not reported yet (a cached account); never gate on that.
  final List<String>? profileMissing;

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: asInt(j['id']),
        name: asStr(j['name']) ?? '',
        email: asStr(j['email']),
        phone: asStr(j['phone']),
        status: asStr(j['status']) ?? 'active',
        students: j['students'] is List ? asList(j['students'], Student.fromJson) : null,
        features: j['features'] is List ? asStrList(j['features']) : null,
        studentSlots: j['student_slots'] == null ? null : asInt(j['student_slots']),
        studentSlotsFree: j['student_slots_free'] == null ? null : asInt(j['student_slots_free']),
        profileMissing: j['profile_missing'] is List ? asStrList(j['profile_missing']) : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'status': status,
        if (students != null) 'students': students!.map((s) => s.toJson()).toList(),
        if (features != null) 'features': features,
        if (studentSlots != null) 'student_slots': studentSlots,
        if (studentSlotsFree != null) 'student_slots_free': studentSlotsFree,
        if (profileMissing != null) 'profile_missing': profileMissing,
      };
}

class StudentProgress {
  StudentProgress({
    this.pointsTotal = 0,
    this.xpTotal = 0,
    this.level = 1,
    this.coins = 0,
    this.streakCurrent = 0,
    this.streakBest = 0,
    this.totalAnswered = 0,
    this.totalCorrect = 0,
    this.totalWrong = 0,
    this.accuracy = 0,
  });

  /// Leaderboard points.
  final int pointsTotal;

  /// What the level climbs on.
  final int xpTotal;
  final int level;
  final int coins;
  final int streakCurrent;
  final int streakBest;
  final int totalAnswered;
  final int totalCorrect;
  final int totalWrong;
  final double accuracy;

  factory StudentProgress.fromJson(Map<String, dynamic>? j) {
    if (j == null) return StudentProgress();
    return StudentProgress(
      pointsTotal: asInt(j['points_total']),
      xpTotal: asInt(j['xp_total']),
      level: asInt(j['level'], 1),
      coins: asInt(j['coins']),
      streakCurrent: asInt(j['streak_current']),
      streakBest: asInt(j['streak_best']),
      totalAnswered: asInt(j['total_answered']),
      totalCorrect: asInt(j['total_correct']),
      totalWrong: asInt(j['total_wrong']),
      accuracy: asDouble(j['accuracy']),
    );
  }

  Map<String, dynamic> toJson() => {
        'points_total': pointsTotal,
        'xp_total': xpTotal,
        'level': level,
        'coins': coins,
        'streak_current': streakCurrent,
        'streak_best': streakBest,
        'total_answered': totalAnswered,
        'total_correct': totalCorrect,
        'total_wrong': totalWrong,
        'accuracy': accuracy,
      };
}

class Student {
  Student({
    required this.id,
    required this.name,
    this.grade,
    this.school,
    this.schoolNameOther,
    this.mediumPreference = 'ml',
    this.examCategory,
    this.examCategoryLocked = false,
    this.isDefault = false,
    this.status = 'active',
    this.dob,
    this.age,
    this.gender,
    this.avatar,
    this.districtId,
    this.subDistrictId,
    this.profileMissing,
    StudentProgress? progress,
  }) : progress = progress ?? StudentProgress();

  final int id;
  final String name;
  final Grade? grade;
  final School? school;
  final String? schoolNameOther;

  /// `ml` | `en`
  final String mediumPreference;
  final ExamCategory? examCategory;
  final bool examCategoryLocked;
  final bool isDefault;
  final String status;

  /// `YYYY-MM-DD`.
  final String? dob;
  final int? age;

  /// `male` | `female` | `other`
  final String? gender;
  final String? avatar;

  /// Where the child studies - kept even without a school, for the district boards.
  final int? districtId;
  final int? subDistrictId;

  /// A subset of `gender`, `district`, `school`. Null = not reported yet.
  final List<String>? profileMissing;
  final StudentProgress progress;

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: asInt(j['id']),
        name: asStr(j['name']) ?? '',
        grade: asMap(j['grade']) == null ? null : Grade.fromJson(asMap(j['grade'])!),
        school: asMap(j['school']) == null ? null : School.fromJson(asMap(j['school'])!),
        schoolNameOther: asStr(j['school_name_other']),
        mediumPreference: asStr(j['medium_preference']) ?? 'ml',
        examCategory: asMap(j['exam_category']) == null ? null : ExamCategory.fromJson(asMap(j['exam_category'])!),
        examCategoryLocked: asBool(j['exam_category_locked']),
        isDefault: asBool(j['is_default']),
        status: asStr(j['status']) ?? 'active',
        dob: asStr(j['dob']),
        age: asIntOrNull(j['age']),
        gender: asStr(j['gender']),
        avatar: asStr(j['avatar']),
        districtId: asIntOrNull(j['district_id']),
        subDistrictId: asIntOrNull(j['sub_district_id']),
        profileMissing: j['profile_missing'] is List ? asStrList(j['profile_missing']) : null,
        progress: StudentProgress.fromJson(asMap(j['progress'])),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'grade': grade?.toJson(),
        'school': school?.toJson(),
        'school_name_other': schoolNameOther,
        'medium_preference': mediumPreference,
        'exam_category': examCategory?.toJson(),
        'exam_category_locked': examCategoryLocked,
        'is_default': isDefault,
        'status': status,
        'dob': dob,
        'age': age,
        'gender': gender,
        'avatar': avatar,
        'district_id': districtId,
        'sub_district_id': subDistrictId,
        if (profileMissing != null) 'profile_missing': profileMissing,
        'progress': progress.toJson(),
      };
}

// ---------------------------------------------------------------------------
// The feed
// ---------------------------------------------------------------------------

class QuestionOption {
  QuestionOption({required this.id, required this.body});
  final int id;
  final String body;

  factory QuestionOption.fromJson(Map<String, dynamic> j) =>
      QuestionOption(id: asInt(j['id']), body: asStr(j['body']) ?? '');
}

/// The right-hand column of a match question, already shuffled by the server.
class MatchRight {
  MatchRight({required this.index, required this.body});
  final int index;
  final String body;

  factory MatchRight.fromJson(Map<String, dynamic> j) =>
      MatchRight(index: asInt(j['index']), body: asStr(j['body']) ?? '');
}

class QuestionPayload {
  QuestionPayload({this.left = const [], this.right = const [], this.blanks = const [], this.hint});
  final List<String> left;
  final List<MatchRight> right;

  /// Blank positions.
  final List<int> blanks;
  final String? hint;

  factory QuestionPayload.fromJson(Map<String, dynamic> j) => QuestionPayload(
        left: asStrList(j['left']),
        right: asList(j['right'], MatchRight.fromJson),
        blanks: (j['blanks'] is List)
            ? (j['blanks'] as List).map((b) => asInt(asMap(b)?['position'])).toList()
            : const [],
        hint: asStr(j['hint']),
      );
}

/// A question as it arrives from `GET /feed/next`. No `is_correct`, no correct
/// option, no `explanation` - the server cannot send them on this endpoint.
class FeedQuestion {
  FeedQuestion({
    required this.id,
    required this.type,
    required this.difficulty,
    this.medium,
    required this.body,
    this.image,
    this.gradeId,
    required this.subjectId,
    this.points = 0,
    this.options = const [],
    this.payload,
    this.isNew = false,
  });

  final int id;
  final String type;
  final String difficulty;
  final String? medium;
  final String body;
  final String? image;
  final int? gradeId;
  final int subjectId;
  final int points;
  final List<QuestionOption> options;
  final QuestionPayload? payload;

  /// Added recently, and not tried yet: right first time earns extra XP.
  final bool isNew;

  factory FeedQuestion.fromJson(Map<String, dynamic> j) => FeedQuestion(
        id: asInt(j['id']),
        type: asStr(j['type']) ?? QuestionType.mcq,
        difficulty: asStr(j['difficulty']) ?? 'easy',
        medium: asStr(j['medium']),
        body: asStr(j['body']) ?? '',
        image: asStr(j['image']),
        gradeId: asIntOrNull(j['grade_id']),
        subjectId: asInt(j['subject_id']),
        points: asInt(j['points']),
        options: asList(j['options'], QuestionOption.fromJson),
        payload: asMap(j['payload']) == null ? null : QuestionPayload.fromJson(asMap(j['payload'])!),
        isNew: asBool(j['is_new']),
      );
}

/// A curated set of questions, from `GET question-groups`.
class QuestionGroup {
  QuestionGroup({
    required this.id,
    required this.type,
    required this.feature,
    required this.medium,
    required this.name,
    this.description,
    this.iconUrl,
    this.isFeatured = false,
    this.gradeId,
    this.subjectId,
    this.subjectName,
    this.questionCount = 0,
    this.attended = 0,
    this.playable = 0,
    this.percent = 0,
  });

  final int id;

  /// `quiz` | `read_and_answer` | `watch_and_answer`
  final String type;
  final String feature;
  final String medium;
  final String name;
  final String? description;
  final String? iconUrl;
  final bool isFeatured;
  final int? gradeId;
  final int? subjectId;

  /// In the reader's language, for the subject-wise filter.
  final String? subjectName;
  final int questionCount;

  /// How far this child is: [attended] of the [playable] questions they can be
  /// asked. All zero from an older API.
  final int attended;
  final int playable;
  final int percent;

  factory QuestionGroup.fromJson(Map<String, dynamic> j) => QuestionGroup(
        id: asInt(j['id']),
        type: asStr(j['type']) ?? 'quiz',
        feature: asStr(j['feature']) ?? Feature.groupQuiz,
        medium: asStr(j['medium']) ?? 'ml',
        name: asStr(j['name']) ?? '',
        description: asStr(j['description']),
        iconUrl: asStr(j['icon_url']),
        isFeatured: asBool(j['is_featured']),
        gradeId: asIntOrNull(j['grade_id']),
        subjectId: asIntOrNull(j['subject_id']),
        subjectName: asStr(asMap(j['subject'])?['name']),
        questionCount: asInt(j['question_count']),
        attended: asInt(asMap(j['progress'])?['attended']),
        playable: asInt(asMap(j['progress'])?['total']),
        percent: asInt(asMap(j['progress'])?['percent']),
      );
}

class GroupProgress {
  GroupProgress({this.total = 0, this.answered = 0, this.remaining = 0});
  final int total;
  final int answered;
  final int remaining;

  factory GroupProgress.fromJson(Map<String, dynamic>? j) => GroupProgress(
        total: asInt(j?['total']),
        answered: asInt(j?['answered']),
        remaining: asInt(j?['remaining']),
      );
}

/// One group opened, from `GET question-groups/{id}`.
class QuestionGroupDetail {
  QuestionGroupDetail({
    required this.id,
    required this.type,
    required this.feature,
    required this.medium,
    required this.name,
    this.description,
    this.iconUrl,
    this.isFeatured = false,
    this.gradeId,
    this.subjectId,
    this.referenceText,
    this.videoUrl,
    this.photos = const [],
    required this.progress,
    this.questions = const [],
    this.sets = const [],
    this.currentSet,
    this.report,
    this.certificate,
  });

  final int id;
  final String type;
  final String feature;
  final String medium;
  final String name;
  final String? description;
  final String? iconUrl;
  final bool isFeatured;
  final int? gradeId;
  final int? subjectId;

  /// The passage, for `read_and_answer`.
  final String? referenceText;

  /// The video, for `watch_and_answer`.
  final String? videoUrl;

  /// Photo URLs for `read_and_answer`, in carousel order.
  final List<String> photos;
  final GroupProgress progress;

  /// Only what is still to answer.
  /// With `?sets=1` on a special day: only what is left of the current set, or
  /// the missed ones once every question is attended.
  final List<FeedQuestion> questions;

  /// The four below: special days (`quiz`) asked for with `?sets=1` only.
  final List<GroupSet> sets;

  /// The set being played; null once every question is attended.
  final int? currentSet;
  final GroupReport? report;
  final GroupCertificate? certificate;

  factory QuestionGroupDetail.fromJson(Map<String, dynamic> j) => QuestionGroupDetail(
        id: asInt(j['id']),
        type: asStr(j['type']) ?? 'quiz',
        feature: asStr(j['feature']) ?? Feature.groupQuiz,
        medium: asStr(j['medium']) ?? 'ml',
        name: asStr(j['name']) ?? '',
        description: asStr(j['description']),
        iconUrl: asStr(j['icon_url']),
        isFeatured: asBool(j['is_featured']),
        gradeId: asIntOrNull(j['grade_id']),
        subjectId: asIntOrNull(j['subject_id']),
        referenceText: asStr(j['reference_text']),
        videoUrl: asStr(j['video_url']),
        photos: asList(j['photos'], (p) => asStr(p['url']) ?? '').where((u) => u.isNotEmpty).toList(),
        progress: GroupProgress.fromJson(asMap(j['progress'])),
        questions: asList(j['questions'], FeedQuestion.fromJson),
        sets: asList(j['sets'], GroupSet.fromJson),
        currentSet: asIntOrNull(j['current_set']),
        report: asMap(j['report']) == null ? null : GroupReport.fromJson(asMap(j['report'])!),
        certificate: asMap(j['certificate']) == null ? null : GroupCertificate.fromJson(asMap(j['certificate'])!),
      );
}

/// Five questions of a special day.
class GroupSet {
  const GroupSet({
    required this.number,
    required this.total,
    this.attended = 0,
    this.correct = 0,
    this.points = 0,
    this.status = 'locked',
  });

  final int number;
  final int total;
  final int attended;
  final int correct;
  final int points;

  /// `done` | `current` | `locked` - locked opens when the one before is done.
  final String status;

  factory GroupSet.fromJson(Map<String, dynamic> j) => GroupSet(
        number: asInt(j['number']),
        total: asInt(j['total']),
        attended: asInt(j['attended']),
        correct: asInt(j['correct']),
        points: asInt(j['points']),
        status: asStr(j['status']) ?? 'locked',
      );
}

/// A child's special day in numbers. [attended] is answered at all, right or
/// wrong, and [percent] counts that.
class GroupReport {
  const GroupReport({
    required this.total,
    this.attended = 0,
    this.pending = 0,
    this.correct = 0,
    this.wrong = 0,
    this.percent = 0,
    this.points = 0,
  });

  final int total;
  final int attended;
  final int pending;
  final int correct;
  final int wrong;
  final int percent;
  final int points;

  bool get complete => total > 0 && pending == 0;

  factory GroupReport.fromJson(Map<String, dynamic> j) => GroupReport(
        total: asInt(j['total']),
        attended: asInt(j['attended']),
        pending: asInt(j['pending']),
        correct: asInt(j['correct']),
        wrong: asInt(j['wrong']),
        percent: asInt(j['percent']),
        points: asInt(j['points']),
      );
}

/// Earned once every question is attended - the server's decision, not ours.
class GroupCertificate {
  const GroupCertificate({this.enabled = false, this.earned = false, this.completedAt});

  final bool enabled;
  final bool earned;
  final String? completedAt;

  factory GroupCertificate.fromJson(Map<String, dynamic> j) => GroupCertificate(
        enabled: asBool(j['enabled']),
        earned: asBool(j['earned']),
        completedAt: asStr(j['completed_at']),
      );
}

/// `GET question-groups/{id}/leaderboard` - one special day's own board.
class GroupLeaderboard {
  const GroupLeaderboard({this.entries = const [], this.me, this.myRank, this.outOf = 0});

  final List<LeaderboardEntry> entries;

  /// The child's own row when it is below the places listed.
  final LeaderboardEntry? me;
  final int? myRank;
  final int outOf;

  factory GroupLeaderboard.fromJson(Map<String, dynamic> j) => GroupLeaderboard(
        entries: asList(j['entries'], LeaderboardEntry.fromJson),
        me: asMap(j['me']) == null ? null : LeaderboardEntry.fromJson(asMap(j['me'])!),
        myRank: asIntOrNull(j['my_rank']),
        outOf: asInt(j['out_of']),
      );
}

/// Every answer shape the backend accepts, by question type:
///   {option_id: n} | {option_ids: [..]} | {pairs: {"0": 2}} | {blanks: {"0": "word"}}
typedef AnswerPayload = Map<String, dynamic>;

class EarnedBadge {
  EarnedBadge({required this.id, required this.code, required this.name, this.description, this.icon, this.iconUrl, this.earnedAt});
  final int id;
  final String code;
  final String name;
  final String? description;
  final String? icon;

  /// The picture uploaded in the admin panel. Null from an older API too.
  final String? iconUrl;
  final String? earnedAt;

  factory EarnedBadge.fromJson(Map<String, dynamic> j) => EarnedBadge(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        description: asStr(j['description']),
        icon: asStr(j['icon']),
        iconUrl: asStr(j['icon_url']),
        earnedAt: asStr(j['earned_at']),
      );
}

class LevelRef {
  LevelRef({required this.number, this.title});
  final int number;
  final String? title;

  factory LevelRef.fromJson(Map<String, dynamic> j) => LevelRef(number: asInt(j['number']), title: asStr(j['title']));
}

/// The response to `POST /answers` - the only place the correct answer appears.
class AnswerResult {
  AnswerResult({
    required this.questionId,
    required this.isCorrect,
    this.yourAnswer = const {},
    this.correctAnswer = const {},
    this.explanation,
    this.pointsAwarded = 0,
    this.xpAwarded = 0,
    this.attempt = 1,
    this.scored = true,
    this.timeTakenMs = 0,
    this.streakCorrect = 0,
    this.nextReviewAt,
    this.levelUp = false,
    this.level,
    this.badgesEarned = const [],
  });

  final int questionId;
  final bool isCorrect;
  final Map<String, dynamic> yourAnswer;
  final Map<String, dynamic> correctAnswer;
  final String? explanation;
  final int pointsAwarded;

  /// Moves the level. A wrong answer earns a little too.
  final int xpAwarded;
  final int attempt;
  final bool scored;
  final int timeTakenMs;
  final int streakCorrect;
  final String? nextReviewAt;
  final bool levelUp;
  final LevelRef? level;
  final List<EarnedBadge> badgesEarned;

  factory AnswerResult.fromJson(Map<String, dynamic> j) => AnswerResult(
        questionId: asInt(j['question_id']),
        isCorrect: asBool(j['is_correct']),
        yourAnswer: asMap(j['your_answer']) ?? const {},
        correctAnswer: asMap(j['correct_answer']) ?? const {},
        explanation: asStr(j['explanation']),
        pointsAwarded: asInt(j['points_awarded']),
        xpAwarded: asInt(j['xp_awarded']),
        attempt: asInt(j['attempt'], 1),
        scored: asBool(j['scored'], true),
        timeTakenMs: asInt(j['time_taken_ms']),
        streakCorrect: asInt(j['streak_correct']),
        nextReviewAt: asStr(j['next_review_at']),
        levelUp: asBool(j['level_up']),
        level: asMap(j['level']) == null ? null : LevelRef.fromJson(asMap(j['level'])!),
        badgesEarned: asList(j['badges_earned'], EarnedBadge.fromJson),
      );
}

/// How full Smart Revision is, from `GET me/fix-it`.
class FixItCounts {
  FixItCounts({this.missed = 0, this.wrong = 0, this.total = 0});
  final int missed;
  final int wrong;
  final int total;

  factory FixItCounts.fromJson(Map<String, dynamic>? j) =>
      FixItCounts(missed: asInt(j?['missed']), wrong: asInt(j?['wrong']), total: asInt(j?['total']));
}

/// Today's daily quiz, from `GET daily-quiz`.
class DailyQuiz {
  DailyQuiz({
    required this.id,
    required this.date,
    this.total = 0,
    this.answered = 0,
    this.correct = 0,
    this.pointsEarned = 0,
    this.pointsMultiplier = 2,
    this.isComplete = false,
    required this.nextQuizAt,
    this.questions,
  });

  final int id;
  final String date;
  final int total;
  final int answered;
  final int correct;
  final int pointsEarned;
  final double pointsMultiplier;
  final bool isComplete;
  final String nextQuizAt;
  final List<FeedQuestion>? questions;

  factory DailyQuiz.fromJson(Map<String, dynamic> j) => DailyQuiz(
        id: asInt(j['id']),
        date: asStr(j['date']) ?? '',
        total: asInt(j['total']),
        answered: asInt(j['answered']),
        correct: asInt(j['correct']),
        pointsEarned: asInt(j['points_earned']),
        pointsMultiplier: asDouble(j['points_multiplier'], 2),
        isComplete: asBool(j['is_complete']),
        nextQuizAt: asStr(j['next_quiz_at']) ?? '',
        questions: j['questions'] is List ? asList(j['questions'], FeedQuestion.fromJson) : null,
      );
}

class DailyQuizAnswerResult {
  DailyQuizAnswerResult({required this.answer, required this.dailyQuiz});
  final AnswerResult answer;
  final DailyQuiz dailyQuiz;

  factory DailyQuizAnswerResult.fromJson(Map<String, dynamic> j) => DailyQuizAnswerResult(
        answer: AnswerResult.fromJson(asMap(j['answer']) ?? const {}),
        dailyQuiz: DailyQuiz.fromJson(asMap(j['daily_quiz']) ?? const {}),
      );
}

// ---------------------------------------------------------------------------
// Progress, rewards, rankings
// ---------------------------------------------------------------------------

class SubjectProgress {
  SubjectProgress({
    required this.subject,
    this.currentDifficulty = 'easy',
    this.answered = 0,
    this.correct = 0,
    this.wrong = 0,
    this.accuracy = 0,
    this.mastery = 0,
    this.points = 0,
    this.streakCorrect = 0,
  });

  final Subject subject;
  final String currentDifficulty;
  final int answered;
  final int correct;
  final int wrong;
  final double accuracy;

  /// 0-100.
  final double mastery;

  /// Points earned in this subject.
  final int points;
  final int streakCorrect;

  factory SubjectProgress.fromJson(Map<String, dynamic> j) => SubjectProgress(
        subject: Subject.fromJson(asMap(j['subject']) ?? const {}),
        currentDifficulty: asStr(j['current_difficulty']) ?? 'easy',
        answered: asInt(j['answered']),
        correct: asInt(j['correct']),
        wrong: asInt(j['wrong']),
        accuracy: asDouble(j['accuracy']),
        mastery: asDouble(j['mastery']),
        points: asInt(j['points']),
        streakCorrect: asInt(j['streak_correct']),
      );
}

/// The child's place on the ladder. It runs on XP and has no top: there is
/// always a next level.
class LevelStanding {
  LevelStanding({required this.number, this.title, this.xpIntoLevel = 0, this.xpToNext = 0});

  final int number;

  /// Null past the levels an admin has named.
  final String? title;

  /// XP earned since this level began.
  final int xpIntoLevel;
  final int xpToNext;

  /// The XP this level spans, end to end.
  int get span => xpIntoLevel + xpToNext;

  /// How full the level's bar is, 0-100.
  double get percent => span > 0 ? (xpIntoLevel / span * 100).clamp(0, 100).toDouble() : 100;

  // The `points_*` names are what a server from before XP sends.
  factory LevelStanding.fromJson(Map<String, dynamic>? j) => LevelStanding(
        number: asInt(j?['number'], 1),
        title: asStr(j?['title']),
        xpIntoLevel: asInt(j?['xp_into_level'] ?? j?['points_into_level']),
        xpToNext: asInt(j?['xp_to_next'] ?? j?['points_to_next']),
      );
}

class JourneyLevel {
  JourneyLevel({
    required this.number,
    this.title,
    this.xpRequired = 0,
    this.state = 'locked',
    this.xpToUnlock = 0,
    this.newQuestions = 0,
    this.reward,
  });

  final int number;

  /// Null past the levels an admin has named.
  final String? title;
  final int xpRequired;

  /// `done` | `current` | `locked`
  final String state;
  final int xpToUnlock;

  /// New questions pinned here, not tried yet. Always 0 on a locked level.
  final int newQuestions;
  final Map<String, dynamic>? reward;

  /// The same level drawn in another [state], while the pin walks the road.
  JourneyLevel withState(String state) => JourneyLevel(
        number: number,
        title: title,
        xpRequired: xpRequired,
        state: state,
        xpToUnlock: xpToUnlock,
        newQuestions: newQuestions,
        reward: reward,
      );

  factory JourneyLevel.fromJson(Map<String, dynamic> j) => JourneyLevel(
        number: asInt(j['number']),
        title: asStr(j['title']),
        xpRequired: asInt(j['xp_required'] ?? j['points_required']),
        state: asStr(j['state']) ?? 'locked',
        xpToUnlock: asInt(j['xp_to_unlock'] ?? j['points_to_unlock']),
        newQuestions: asInt(j['new_questions']),
        reward: asMap(j['reward']),
      );
}

/// `GET me/journey` - the ladder plus this child's place on it.
class Journey {
  Journey({this.xpTotal = 0, this.newQuestions = 0, required this.level, this.levels = const []});
  final int xpTotal;

  /// Every new question waiting, on a level or not: what `feed/next?new=1` serves.
  final int newQuestions;
  final LevelStanding level;
  final List<JourneyLevel> levels;

  factory Journey.fromJson(Map<String, dynamic> j) => Journey(
        xpTotal: asInt(j['xp_total'] ?? j['points_total']),
        newQuestions: asInt(j['new_questions']),
        level: LevelStanding.fromJson(asMap(j['level'])),
        levels: asList(j['levels'], JourneyLevel.fromJson),
      );
}

class ProgressSummary {
  ProgressSummary({
    this.pointsTotal = 0,
    this.coins = 0,
    required this.level,
    this.streakCurrent = 0,
    this.streakBest = 0,
    this.lastActiveOn,
    this.answered = 0,
    this.correct = 0,
    this.wrong = 0,
    this.accuracy = 0,
    this.timeSpentMs = 0,
    this.subjects = const [],
  });

  final int pointsTotal;
  final int coins;
  final LevelStanding level;
  final int streakCurrent;
  final int streakBest;
  final String? lastActiveOn;
  final int answered;
  final int correct;
  final int wrong;
  final double accuracy;
  final int timeSpentMs;
  final List<SubjectProgress> subjects;

  factory ProgressSummary.fromJson(Map<String, dynamic> j) {
    final streak = asMap(j['streak']);
    final totals = asMap(j['totals']);
    return ProgressSummary(
      pointsTotal: asInt(j['points_total']),
      coins: asInt(j['coins']),
      level: LevelStanding.fromJson(asMap(j['level'])),
      streakCurrent: asInt(streak?['current']),
      streakBest: asInt(streak?['best']),
      lastActiveOn: asStr(streak?['last_active_on']),
      answered: asInt(totals?['answered']),
      correct: asInt(totals?['correct']),
      wrong: asInt(totals?['wrong']),
      accuracy: asDouble(totals?['accuracy']),
      timeSpentMs: asInt(totals?['time_spent_ms']),
      subjects: asList(j['subjects'], SubjectProgress.fromJson),
    );
  }
}

// ---------------------------------------------------------------------------
// Subscription
// ---------------------------------------------------------------------------

class PlanPrice {
  PlanPrice({
    required this.id,
    required this.period,
    required this.periodLabel,
    this.months = 1,
    this.amount = 0,
    required this.amountDisplay,
    this.baseAmount,
    this.baseAmountDisplay,
    this.hasDiscount = false,
    this.discountPercent = 0,
    this.savingsDisplay,
    this.extraStudentAmount = 0,
    this.extraStudentDisplay = '',
    this.baseExtraStudentAmount,
    this.baseExtraStudentDisplay,
    this.currency = 'INR',
  });

  final int id;

  /// `monthly` | `half_yearly` | `yearly`
  final String period;
  final String periodLabel;
  final int months;

  /// Paise.
  final int amount;
  final String amountDisplay;
  final int? baseAmount;
  final String? baseAmountDisplay;
  final bool hasDiscount;
  final int discountPercent;
  final String? savingsDisplay;
  final int extraStudentAmount;
  final String extraStudentDisplay;
  final int? baseExtraStudentAmount;
  final String? baseExtraStudentDisplay;
  final String currency;

  factory PlanPrice.fromJson(Map<String, dynamic> j) => PlanPrice(
        id: asInt(j['id']),
        period: asStr(j['period']) ?? 'monthly',
        periodLabel: asStr(j['period_label']) ?? '',
        months: asInt(j['months'], 1),
        amount: asInt(j['amount']),
        amountDisplay: asStr(j['amount_display']) ?? '',
        baseAmount: asIntOrNull(j['base_amount']),
        baseAmountDisplay: asStr(j['base_amount_display']),
        hasDiscount: asBool(j['has_discount']),
        discountPercent: asInt(j['discount_percent']),
        savingsDisplay: asStr(j['savings_display']),
        extraStudentAmount: asInt(j['extra_student_amount']),
        extraStudentDisplay: asStr(j['extra_student_display']) ?? '',
        baseExtraStudentAmount: asIntOrNull(j['base_extra_student_amount']),
        baseExtraStudentDisplay: asStr(j['base_extra_student_display']),
        currency: asStr(j['currency']) ?? 'INR',
      );
}

class Plan {
  Plan({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.includedStudents = 1,
    this.includesPremium = false,
    this.trialDays = 0,
    this.isTrial = false,
    this.isFree = false,
    this.extraStudentsAvailable = false,
    this.features = const [],
    this.prices = const [],
  });

  final int id;
  final String code;
  final String name;
  final String? description;
  final int includedStudents;
  final bool includesPremium;
  final int trialDays;
  final bool isTrial;
  final bool isFree;

  /// Whether a place for another student is sold. Off: one account, one student.
  final bool extraStudentsAvailable;
  final List<String> features;
  final List<PlanPrice> prices;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        description: asStr(j['description']),
        includedStudents: asInt(j['included_students'], 1),
        includesPremium: asBool(j['includes_premium']),
        trialDays: asInt(j['trial_days']),
        isTrial: asBool(j['is_trial']),
        isFree: asBool(j['is_free']),
        extraStudentsAvailable: asBool(j['extra_students_available']),
        features: asStrList(j['features']),
        prices: asList(j['prices'], PlanPrice.fromJson),
      );
}

class CheckoutOrder {
  CheckoutOrder({
    required this.paymentId,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.gateway,
    this.key,
  });

  final int paymentId;
  final String orderId;
  final int amount;
  final String currency;
  final String gateway;
  final String? key;

  factory CheckoutOrder.fromJson(Map<String, dynamic> j) => CheckoutOrder(
        paymentId: asInt(j['payment_id']),
        orderId: asStr(j['order_id']) ?? '',
        amount: asInt(j['amount']),
        currency: asStr(j['currency']) ?? 'INR',
        gateway: asStr(j['gateway']) ?? '',
        key: asStr(j['key']),
      );
}

class StandingPrice {
  StandingPrice({required this.period, required this.periodLabel, required this.amount, required this.amountDisplay});
  final String period;
  final String periodLabel;
  final int amount;
  final String amountDisplay;

  factory StandingPrice.fromJson(Map<String, dynamic> j) => StandingPrice(
        period: asStr(j['period']) ?? '',
        periodLabel: asStr(j['period_label']) ?? '',
        amount: asInt(j['amount']),
        amountDisplay: asStr(j['amount_display']) ?? '',
      );
}

class PlanRef {
  PlanRef({required this.id, required this.code, required this.name});
  final int id;
  final String code;
  final String name;

  factory PlanRef.fromJson(Map<String, dynamic> j) =>
      PlanRef(id: asInt(j['id']), code: asStr(j['code']) ?? '', name: asStr(j['name']) ?? '');
}

/// What the family is entitled to.
class SubscriptionStanding {
  SubscriptionStanding({
    required this.status,
    required this.statusLabel,
    this.isEntitled = false,
    this.isTrialing = false,
    this.plan,
    this.price,
    this.slotsTotal = 0,
    this.slotsUsed = 0,
    this.slotsFree = 0,
    this.startsAt,
    this.endsAt,
    this.trialEndsAt,
    this.daysRemaining = 0,
    this.autoRenew = false,
    this.dailyAnswerLimit,
    this.studentName,
    this.categoryCode,
    this.categoryName,
  });

  /// Whose plan this is: each child on an account has their own.
  final String? studentName;

  /// The exam category it covers.
  final String? categoryCode;
  final String? categoryName;

  /// `trialing` | `active` | `past_due` | `cancelled` | `expired`
  final String status;
  final String statusLabel;
  final bool isEntitled;
  final bool isTrialing;
  final PlanRef? plan;
  final StandingPrice? price;
  final int slotsTotal;
  final int slotsUsed;
  final int slotsFree;
  final String? startsAt;
  final String? endsAt;
  final String? trialEndsAt;
  final int daysRemaining;
  final bool autoRenew;
  final int? dailyAnswerLimit;

  factory SubscriptionStanding.fromJson(Map<String, dynamic> j) => SubscriptionStanding(
        status: asStr(j['status']) ?? 'expired',
        statusLabel: asStr(j['status_label']) ?? '',
        isEntitled: asBool(j['is_entitled']),
        isTrialing: asBool(j['is_trialing']),
        plan: asMap(j['plan']) == null ? null : PlanRef.fromJson(asMap(j['plan'])!),
        price: asMap(j['price']) == null ? null : StandingPrice.fromJson(asMap(j['price'])!),
        slotsTotal: asInt(j['slots_total']),
        slotsUsed: asInt(j['slots_used']),
        slotsFree: asInt(j['slots_free']),
        startsAt: asStr(j['starts_at']),
        endsAt: asStr(j['ends_at']),
        trialEndsAt: asStr(j['trial_ends_at']),
        daysRemaining: asInt(j['days_remaining']),
        autoRenew: asBool(j['auto_renew']),
        dailyAnswerLimit: asIntOrNull(j['daily_answer_limit']),
        studentName: asStr(asMap(j['student'])?['name']),
        categoryCode: asStr(asMap(j['exam_category'])?['code']),
        categoryName: asStr(asMap(j['exam_category'])?['name']),
      );

  /// In a few words: "Free trial until 29 Dec", "Gold until 4 Mar", "No plan -
  /// Daily Quiz only". The same wording WhatsApp uses.
  static String label(SubscriptionStanding? s) {
    if (s == null || !s.isEntitled) return 'No plan - Daily Quiz only';
    final ends = DateTime.tryParse(s.endsAt ?? '');
    final until = ends == null ? '' : ' until ${DateFormat('d MMM').format(ends.toLocal())}';
    return s.isTrialing ? 'Free trial$until' : '${s.plan?.name ?? 'Plan'}$until';
  }
}

/// One row of `GET subscriptions`: a child on the account, and their plan.
class ChildPlan {
  ChildPlan({required this.studentId, required this.studentName, this.categoryCode, this.subscription});

  final int studentId;
  final String studentName;
  final String? categoryCode;

  /// Null when the child has no plan in their current category: Daily Quiz only.
  final SubscriptionStanding? subscription;

  bool get isEntitled => subscription?.isEntitled ?? false;

  /// "LSS · Free trial until 29 Dec"
  String get line =>
      [categoryCode, SubscriptionStanding.label(subscription)].nonNulls.where((s) => s.isNotEmpty).join(' · ');

  factory ChildPlan.fromJson(Map<String, dynamic> j) {
    final sub = asMap(j['subscription']);
    return ChildPlan(
      studentId: asInt(asMap(j['student'])?['id']),
      studentName: asStr(asMap(j['student'])?['name']) ?? '',
      categoryCode: asStr(asMap(j['exam_category'])?['code']),
      subscription: sub == null ? null : SubscriptionStanding.fromJson(sub),
    );
  }
}

class BadgeProgress {
  BadgeProgress({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.icon,
    this.iconUrl,
    this.progress = 0,
    this.target = 0,
    this.percent = 0,
    this.afterLevel,
    this.locked = false,
    this.earned = false,
    this.earnedAt,
  });

  final int id;
  final String code;
  final String name;
  final String? description;
  final String? icon;

  /// The picture uploaded in the admin panel. Null from an older API too.
  final String? iconUrl;
  final int progress;
  final int target;
  final double percent;

  /// The level to finish before this badge can be won, for the big score badges.
  final int? afterLevel;

  /// Still behind that level.
  final bool locked;
  final bool earned;
  final String? earnedAt;

  factory BadgeProgress.fromJson(Map<String, dynamic> j) => BadgeProgress(
        id: asInt(j['id']),
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        description: asStr(j['description']),
        icon: asStr(j['icon']),
        iconUrl: asStr(j['icon_url']),
        progress: asInt(j['progress']),
        target: asInt(j['target']),
        percent: asDouble(j['percent']),
        afterLevel: asIntOrNull(j['after_level']),
        locked: asBool(j['locked']),
        earned: asBool(j['earned']),
        earnedAt: asStr(j['earned_at']),
      );
}

/// One topic of the how-to guide, from `GET tutorial`. Both languages arrive
/// together, keyed `ml` and `en`.
class TutorialTopic {
  TutorialTopic({required this.key, required this.emoji, required this.title, required this.steps});
  final String key;
  final String emoji;
  final Map<String, String> title;
  final Map<String, List<String>> steps;

  factory TutorialTopic.fromJson(Map<String, dynamic> j) {
    final title = asMap(j['title']) ?? const {};
    final steps = asMap(j['steps']) ?? const {};
    return TutorialTopic(
      key: asStr(j['key']) ?? '',
      emoji: asStr(j['emoji']) ?? '💡',
      title: {for (final l in const ['ml', 'en']) l: asStr(title[l]) ?? ''},
      steps: {for (final l in const ['ml', 'en']) l: asStrList(steps[l])},
    );
  }
}

/// What Timed Quiz can be narrowed to, from `GET feed/timed-options`.
class TimedOptions {
  TimedOptions({
    this.subjects = const [],
    this.examCategories = const [],
    this.difficulties = const [],
  });

  final List<Subject> subjects;
  final List<ExamCategory> examCategories;
  final List<TimedChoice> difficulties;

  factory TimedOptions.fromJson(Map<String, dynamic> j) => TimedOptions(
        subjects: asList(j['subjects'], Subject.fromJson),
        examCategories: asList(j['exam_categories'], ExamCategory.fromJson),
        difficulties: asList(j['difficulties'], TimedChoice.fromJson),
      );
}

class TimedChoice {
  TimedChoice({required this.value, required this.label});
  final String value;
  final String label;

  factory TimedChoice.fromJson(Map<String, dynamic> j) =>
      TimedChoice(value: asStr(j['value']) ?? '', label: asStr(j['label']) ?? '');
}

/// `overall` | `grade` | `school` | `sub_district` | `district` | `state`
abstract final class RankScope {
  static const overall = 'overall';
  static const grade = 'grade';
  static const school = 'school';
  static const subDistrict = 'sub_district';
  static const district = 'district';
  static const state = 'state';
  static const all = [overall, grade, school, subDistrict, district, state];
}

/// `daily` | `weekly` | `monthly` | `yearly` | `all_time`
abstract final class RankPeriod {
  static const daily = 'daily';
  static const weekly = 'weekly';
  static const monthly = 'monthly';
  static const yearly = 'yearly';
  static const allTime = 'all_time';
  static const all = [daily, weekly, monthly, yearly, allTime];
}

class LeaderboardStudent {
  LeaderboardStudent({required this.id, required this.name, this.avatar, this.grade, this.school, this.examCategory});
  final int id;
  final String name;
  final String? avatar;
  final int? grade;
  final String? school;
  final String? examCategory;

  factory LeaderboardStudent.fromJson(Map<String, dynamic> j) => LeaderboardStudent(
        id: asInt(j['id']),
        name: asStr(j['name']) ?? '',
        avatar: asStr(j['avatar']),
        grade: asIntOrNull(j['grade']),
        school: asStr(j['school']),
        examCategory: asStr(j['exam_category']),
      );
}

class LeaderboardEntry {
  LeaderboardEntry({
    required this.rank,
    this.points = 0,
    this.answered = 0,
    this.correct = 0,
    this.accuracy = 0,
    required this.student,
    this.isMe = false,
  });

  final int rank;
  final int points;
  final int answered;
  final int correct;
  final double accuracy;
  final LeaderboardStudent student;
  final bool isMe;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        rank: asInt(j['rank']),
        points: asInt(j['points']),
        answered: asInt(j['answered']),
        correct: asInt(j['correct']),
        accuracy: asDouble(j['accuracy']),
        student: LeaderboardStudent.fromJson(asMap(j['student']) ?? const {}),
        isMe: asBool(j['is_me']),
      );
}

class RankStanding {
  RankStanding({required this.rank, this.points = 0, this.accuracy = 0, this.outOf});
  final int rank;
  final int points;
  final double accuracy;
  final int? outOf;

  factory RankStanding.fromJson(Map<String, dynamic> j) => RankStanding(
        rank: asInt(j['rank']),
        points: asInt(j['points']),
        accuracy: asDouble(j['accuracy']),
        outOf: asIntOrNull(j['out_of']),
      );
}

/// `GET /me/rank` answers for every scope at once. A scope the student is not
/// part of is simply absent from [ranks].
class MyRanks {
  MyRanks({required this.period, this.periodKey = '', this.subjectId = 0, this.examCategoryId = 0, this.ranks = const {}});
  final String period;
  final String periodKey;
  final int subjectId;
  final int examCategoryId;
  final Map<String, RankStanding> ranks;

  factory MyRanks.fromJson(Map<String, dynamic> j) {
    final raw = asMap(j['ranks']) ?? const {};
    final ranks = <String, RankStanding>{};
    raw.forEach((k, v) {
      final m = asMap(v);
      if (m != null) ranks[k] = RankStanding.fromJson(m);
    });
    return MyRanks(
      period: asStr(j['period']) ?? 'monthly',
      periodKey: asStr(j['period_key']) ?? '',
      subjectId: asInt(j['subject_id']),
      examCategoryId: asInt(j['exam_category_id']),
      ranks: ranks,
    );
  }
}

// ---------------------------------------------------------------------------
// Notifications
// ---------------------------------------------------------------------------

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    this.title,
    this.body,
    this.icon,
    this.studentId,
    this.studentName,
    this.supportTicketId,
    this.destination,
    this.destinationId,
    this.studentIds = const [],
    this.isRead = false,
    this.readAt,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String? title;
  final String? body;
  final String? icon;
  final int? studentId;
  final String? studentName;

  /// Set on help desk notifications, so tapping one opens the thread.
  final int? supportTicketId;

  /// Where tapping it leads, and the id that needs - `NotificationTarget`.
  /// Null from a server that predates it.
  final String? destination;
  final String? destinationId;

  /// The children it is about; empty for the whole family.
  final List<int> studentIds;
  final bool isRead;
  final String? readAt;
  final String createdAt;

  AppNotification copyWith({bool? isRead, String? readAt}) => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        icon: icon,
        studentId: studentId,
        studentName: studentName,
        supportTicketId: supportTicketId,
        destination: destination,
        destinationId: destinationId,
        studentIds: studentIds,
        isRead: isRead ?? this.isRead,
        readAt: readAt ?? this.readAt,
        createdAt: createdAt,
      );

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: asStr(j['id']) ?? '',
        type: asStr(j['type']) ?? '',
        title: asStr(j['title']),
        body: asStr(j['body']),
        icon: asStr(j['icon']),
        studentId: asIntOrNull(j['student_id']),
        studentName: asStr(j['student_name']),
        supportTicketId: asIntOrNull(j['support_ticket_id']),
        destination: asStr(j['destination']),
        destinationId: asStr(j['destination_id']),
        studentIds: [
          if (j['student_ids'] case final List<dynamic> ids)
            for (final id in ids) ?asIntOrNull(id),
        ],
        isRead: asBool(j['is_read']),
        readAt: asStr(j['read_at']),
        createdAt: asStr(j['created_at']) ?? '',
      );
}


// ---------------------------------------------------------------------------
// Help desk - backend docs/help-desk.md
// ---------------------------------------------------------------------------

/// Why a child is writing. The values are the backend's `SupportCategory`.
abstract final class SupportCategory {
  static const questionError = 'question_error';
  static const doubt = 'doubt';
  static const technical = 'technical';
  static const other = 'other';

  static const all = [questionError, doubt, technical, other];

  static const labels = {
    questionError: 'Mistake in a question',
    doubt: 'I have a doubt',
    technical: 'Something is not working',
    other: 'Something else',
  };

  static const emojis = {
    questionError: '📝',
    doubt: '🤔',
    technical: '🛠️',
    other: '💬',
  };

  static String label(String c) => labels[c] ?? labels[other]!;
  static String emoji(String c) => emojis[c] ?? emojis[other]!;
}

/// A screenshot. [url] is a signed link that expires - re-open the thread
/// for fresh ones, never store it.
class SupportAttachment {
  SupportAttachment({required this.id, required this.url, this.name, this.mimeType, this.size = 0});

  final int id;
  final String url;
  final String? name;
  final String? mimeType;
  final int size;

  factory SupportAttachment.fromJson(Map<String, dynamic> j) => SupportAttachment(
        id: asInt(j['id']),
        url: asStr(j['url']) ?? '',
        name: asStr(j['name']),
        mimeType: asStr(j['mime_type']),
        size: asInt(j['size']),
      );
}

class SupportMessage {
  SupportMessage({
    required this.id,
    required this.sender,
    required this.isMine,
    this.message,
    this.attachments = const [],
    required this.createdAt,
  });

  final int id;

  /// `student` | `admin`.
  final String sender;
  final bool isMine;
  final String? message;
  final List<SupportAttachment> attachments;
  final String createdAt;

  factory SupportMessage.fromJson(Map<String, dynamic> j) => SupportMessage(
        id: asInt(j['id']),
        sender: asStr(j['sender']) ?? 'student',
        isMine: asBool(j['is_mine']),
        message: asStr(j['message']),
        attachments: asList(j['attachments'], SupportAttachment.fromJson),
        createdAt: asStr(j['created_at']) ?? '',
      );
}

class SupportTicket {
  SupportTicket({
    required this.id,
    required this.category,
    required this.status,
    required this.statusLabel,
    required this.canReply,
    this.questionId,
    this.subject,
    this.lastMessage,
    this.lastMessageAt,
    this.hasUnreadReply = false,
    required this.createdAt,
    this.messages,
  });

  final int id;
  final String category;

  /// `new` | `in_progress` | `resolved` | `closed`.
  final String status;
  final String statusLabel;

  /// False once closed: the thread is read-only and a new one is offered.
  final bool canReply;
  final int? questionId;
  final String? subject;
  final String? lastMessage;
  final String? lastMessageAt;
  final bool hasUnreadReply;
  final String createdAt;

  /// Only on the single-ticket endpoints.
  final List<SupportMessage>? messages;

  factory SupportTicket.fromJson(Map<String, dynamic> j) => SupportTicket(
        id: asInt(j['id']),
        category: asStr(j['category']) ?? SupportCategory.other,
        status: asStr(j['status']) ?? 'new',
        statusLabel: asStr(j['status_label']) ?? '',
        canReply: j['can_reply'] == null ? true : asBool(j['can_reply']),
        questionId: asIntOrNull(j['question_id']),
        subject: asStr(j['subject']),
        lastMessage: asStr(j['last_message']),
        lastMessageAt: asStr(j['last_message_at']),
        hasUnreadReply: asBool(j['has_unread_reply']),
        createdAt: asStr(j['created_at']) ?? '',
        messages: j['messages'] is List ? asList(j['messages'], SupportMessage.fromJson) : null,
      );
}
