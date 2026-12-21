import '../api/api_client.dart';
import '../models/models.dart';

/// The public lookup lists - classes, mediums, exam boards, geography, schools.
///
/// None of it changes during a session, so the small lists are cached for the
/// life of the app: a form that re-mounts should not re-fetch the class list.
class Catalog {
  Catalog(this.api);
  final ApiClient api;

  List<Grade>? _grades;
  List<MediumOption>? _mediums;
  List<ExamCategory>? _examCategories;
  List<GeoOption>? _districts;
  final Map<int, List<GeoOption>> _subDistricts = {};
  final Map<int, List<School>> _schools = {};

  Future<List<Grade>> grades() async =>
      _grades ??= asList(await api.get('catalog/grades', anonymous: true), Grade.fromJson);

  Future<List<MediumOption>> mediums() async =>
      _mediums ??= asList(await api.get('catalog/mediums', anonymous: true), MediumOption.fromJson);

  Future<List<ExamCategory>> examCategories() async => _examCategories ??=
      asList(await api.get('catalog/exam-categories', anonymous: true), ExamCategory.fromJson);

  Future<List<GeoOption>> districts() async =>
      _districts ??= asList(await api.get('catalog/districts', anonymous: true), GeoOption.fromJson);

  Future<List<GeoOption>> subDistricts(int districtId) async =>
      _subDistricts[districtId] ??= asList(
        await api.get('catalog/sub-districts', query: {'district_id': districtId}, anonymous: true),
        GeoOption.fromJson,
      );

  /// Every school in one sub-district, A to Z - sign-up shows them as a list to
  /// read rather than a search. A sub-district has at most ~140, so a few pages
  /// of 100 cover it; the loop stops at the last page (and at ten, as a guard).
  Future<List<School>> schoolsIn(int subDistrictId) async {
    final cached = _schools[subDistrictId];
    if (cached != null) return cached;

    final schools = <School>[];
    for (var page = 1; page <= 10; page++) {
      final result = await api.list(
        'catalog/schools',
        School.fromJson,
        query: {'sub_district_id': subDistrictId, 'per_page': 100, 'page': page, 'sort': 'name_en'},
        anonymous: true,
      );
      schools.addAll(result.items);
      if (page >= result.meta.lastPage) break;
    }

    return _schools[subDistrictId] = schools;
  }

  /// Subjects for the signed-in student's class - not public, and not cached.
  Future<List<Subject>> subjects() async => asList(await api.get('catalog/subjects'), Subject.fromJson);

  /// The curated sets running right now for this student. Not cached: a set
  /// has start and end dates, and the server is the one that knows.
  Future<List<QuestionGroup>> questionGroups({bool featured = false}) async => asList(
        await api.get('question-groups', query: featured ? {'featured': 1} : null),
        QuestionGroup.fromJson,
      );

  /// The school dropdown - a paginated server-side search.
  Future<Paginated<School>> searchSchools(String search, {int? districtId, int? subDistrictId}) =>
      api.list(
        'catalog/schools',
        School.fromJson,
        query: {
          'search': search,
          'district_id': districtId,
          'sub_district_id': subDistrictId,
          'per_page': 20,
        },
        anonymous: true,
      );
}
