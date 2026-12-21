// `GET /me/top-ranks` and the words for a title - `utils/topperTitle.ts`.
//
// The API sends the board (scope, period, place) and nothing about wording;
// the sentence is built here, in one place, so the banner, the list of other
// titles and the certificate can never describe the same win differently.

import 'package:intl/intl.dart';

import 'models.dart';

/// One live board this child is in the top ten of. Best (widest board,
/// longest period) first in the list the API sends.
class TopperTitle {
  const TopperTitle({
    required this.scope,
    required this.period,
    required this.rank,
    required this.points,
    required this.outOf,
    this.scopeId = 0,
    this.place,
    this.periodKey = '',
  });

  /// `overall` | `state` | `district` | `sub_district` | `school` | `grade`.
  final String scope;
  final int scopeId;

  /// The school, district or class name - plain text, worded here.
  final String? place;

  /// `daily` | `weekly` | `monthly` | `yearly` | `all_time`.
  final String period;
  final String periodKey;
  final int rank;
  final int points;
  final int outOf;

  factory TopperTitle.fromJson(Map<String, dynamic> j) => TopperTitle(
    scope: asStr(j['scope']) ?? 'overall',
    scopeId: asInt(j['scope_id']),
    place: asStr(j['place']),
    period: asStr(j['period']) ?? 'all_time',
    periodKey: asStr(j['period_key']) ?? '',
    rank: asInt(j['rank'], 1),
    points: asInt(j['points']),
    outOf: asInt(j['out_of']),
  );

  /// First place - the "topper" - rather than the rest of the top ten.
  bool get isTopper => rank == 1;

  static const _periodWords = {
    'daily': "Today's",
    'weekly': "This week's",
    'monthly': "This month's",
    'yearly': "This year's",
    'all_time': 'The all-time',
  };

  /// For second place down: "today", "this week", "of all time".
  static const _periodTail = {
    'daily': 'today',
    'weekly': 'this week',
    'monthly': 'this month',
    'yearly': 'this year',
    'all_time': 'of all time',
  };

  /// "Today's topper"
  String get headline => '${_periodWords[period] ?? 'The'} topper';

  /// "at GUPS Kottooli", "in Kozhikode district", "on Hywill"
  String get where {
    final p = place ?? '';
    switch (scope) {
      case 'school':
        return p.isNotEmpty ? 'at $p' : 'in your school';
      case 'district':
        return p.isNotEmpty ? 'in $p district' : 'in your district';
      case 'sub_district':
        return p.isNotEmpty ? 'in $p sub-district' : 'in your sub-district';
      case 'state':
        return p.isNotEmpty ? 'in $p' : 'in your state';
      case 'grade':
        return p.isNotEmpty ? 'in $p' : 'in your class';
      default:
        return 'on Hywill';
    }
  }

  /// "Today's topper at GUPS Kottooli" for first place;
  /// "4th at GUPS Kottooli today" for the rest of the top ten.
  String get text => isTopper ? '$headline $where' : '${ordinal(rank)} $where ${_periodTail[period] ?? ''}'.trim();

  /// The same title mid-sentence: "You're today's topper…", "You're 4th…".
  String get inSentence => text.isEmpty ? text : text[0].toLowerCase() + text.substring(1);

  /// "First of 48 children, with 320 points" / "4th of 48 children, with 210 points"
  String get standing =>
      '${isTopper ? 'First' : ordinal(rank)} of $outOf children, with ${NumberFormat.decimalPattern('en_IN').format(points)} points';
}

/// 1 -> "1st", 2 -> "2nd", 11 -> "11th", 22 -> "22nd".
String ordinal(int n) {
  final tens = n % 100;
  if (tens >= 11 && tens <= 13) return '${n}th';
  return '$n${const {1: 'st', 2: 'nd', 3: 'rd'}[n % 10] ?? 'th'}';
}

/// "21 December 2026", in India time like every other day in the app.
String topperDate([DateTime? at]) {
  final ist = (at ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  return '${ist.day} ${months[ist.month - 1]} ${ist.year}';
}
