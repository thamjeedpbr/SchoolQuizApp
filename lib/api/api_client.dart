import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';

/// A typed error carrying the backend's stable `error_code`.
///
/// Every caller branches on [code], never on the message: the codes are part of
/// the contract, the prose is not.
class ApiError implements Exception {
  ApiError(
    this.code,
    this.message,
    this.status, [
    this.errors = const {},
    this.feature,
  ]);

  final String code;
  final String message;
  final int status;
  final Map<String, List<String>> errors;

  /// On FEATURE_LOCKED, the feature the plan leaves out.
  final String? feature;

  /// The first message for a field, for showing under an input.
  String? fieldError(String field) {
    final list = errors[field];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  @override
  String toString() => 'ApiError($code, $status): $message';
}

class ApiMeta {
  ApiMeta({
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
    this.extra = const {},
    this.updatedAt,
    this.nextUpdateAt,
  });

  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;

  /// The whole meta object, for the keys an endpoint adds beside the page ones
  /// (a board's `me` and `out_of`). A key missing here means the API did not
  /// send it, which is not the same as sending null.
  final Map<String, dynamic> extra;

  /// Leaderboards only: when the board's ranks were worked out. Boards are
  /// rebuilt in batches, on intervals set in the admin panel. Null: not built yet.
  final DateTime? updatedAt;

  /// Leaderboards only: when the ranks next change. Null: due now.
  final DateTime? nextUpdateAt;

  factory ApiMeta.fromJson(Map<String, dynamic> j) => ApiMeta(
    currentPage: (j['current_page'] as num?)?.toInt() ?? 1,
    perPage: (j['per_page'] as num?)?.toInt() ?? 0,
    total: (j['total'] as num?)?.toInt() ?? 0,
    lastPage: (j['last_page'] as num?)?.toInt() ?? 1,
    extra: j,
    updatedAt: _time(j['updated_at']),
    nextUpdateAt: _time(j['next_update_at']),
  );

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

class Paginated<T> {
  Paginated(this.items, this.meta);
  final List<T> items;
  final ApiMeta meta;
}

typedef Query = Map<String, Object?>;

/// One file for [ApiClient.multipart].
class UploadFile {
  const UploadFile({
    required this.field,
    required this.bytes,
    required this.filename,
  });

  final String field;
  final List<int> bytes;
  final String filename;
}

/// The single door to the backend - the Flutter twin of the web app's `useApi()`.
///
/// Nothing calls `http` directly. Everything goes through here, so the envelope
/// is unwrapped once, the token is attached once, and a 401 signs the user out
/// in one place rather than in forty.
///
/// Returns the raw decoded `data` (a Map, a List or null); callers map it onto
/// models with the `fromJson` factories in `models/models.dart`.
class ApiClient {
  ApiClient({
    required this.tokenProvider,
    this.onUnauthenticated,
    this.onFeatureLocked,
    this.onProfileIncomplete,
    this.onSubscriptionRequired,
    this.localeProvider,
    this.deviceHeaders,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// Reads the current token - from AuthStore.
  final String? Function() tokenProvider;
  final String Function()? localeProvider;
  final void Function()? onUnauthenticated;
  final void Function()? onFeatureLocked;

  /// PROFILE_INCOMPLETE: the account or student lacks what sign-up now asks
  /// for. Handed the response's `missing` map (`{account: [...], student: [...]}`)
  /// so the "Complete your profile" sheet can open without another request.
  final void Function(Map<String, dynamic>? missing)? onProfileIncomplete;

  /// SUBSCRIPTION_REQUIRED (HTTP 402): a lapsed family asked for, or answered,
  /// a question beyond the free daily quiz. Opens the one "See plans" popup;
  /// the error is still thrown, so the screen can settle into its own state.
  final void Function()? onSubscriptionRequired;

  /// What `readDeviceHeaders` found, sent on every request. Read once at startup;
  /// the first requests wait for it, since they are the ones that sign in or
  /// re-read the account.
  final Future<Map<String, String>>? deviceHeaders;

  final http.Client _http;

  static const _timeout = Duration(seconds: 25);

  Future<dynamic> get(String path, {Query? query, bool anonymous = false}) =>
      _request('GET', path, query: query, anonymous: anonymous);

  Future<dynamic> post(String path, {Object? body, bool anonymous = false}) =>
      _request('POST', path, body: body, anonymous: anonymous);

  Future<dynamic> patch(String path, {Object? body}) =>
      _request('PATCH', path, body: body);

  Future<dynamic> del(String path, {Object? body}) =>
      _request('DELETE', path, body: body);

  /// A `multipart/form-data` POST, for requests that carry files (help desk
  /// screenshots). Fields are sent as strings; [files] go under their own
  /// field names, e.g. `attachments[]`.
  Future<dynamic> multipart(
    String path, {
    Map<String, String> fields = const {},
    List<UploadFile> files = const [],
  }) async {
    final envelope = await _send('POST', path, fields: fields, files: files);
    return envelope['data'];
  }

  /// Same as [get], but keeps the pagination meta alongside the rows.
  Future<Paginated<T>> list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Query? query,
    bool anonymous = false,
  }) async {
    final envelope = await _send(
      'GET',
      path,
      query: query,
      anonymous: anonymous,
    );
    final rows = (envelope['data'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(fromJson)
        .toList();
    final meta = envelope['meta'] is Map<String, dynamic>
        ? ApiMeta.fromJson(envelope['meta'] as Map<String, dynamic>)
        : ApiMeta(
            currentPage: 1,
            perPage: rows.length,
            total: rows.length,
            lastPage: 1,
          );

    return Paginated(rows, meta);
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Query? query,
    Object? body,
    bool anonymous = false,
  }) async {
    final envelope = await _send(
      method,
      path,
      query: query,
      body: body,
      anonymous: anonymous,
    );

    // The envelope is unwrapped here and nowhere else.
    return envelope['data'];
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Query? query,
    Object? body,
    bool anonymous = false,
    Map<String, String>? fields,
    List<UploadFile>? files,
  }) async {
    final uri = _uri(path, query);

    final headers = <String, String>{
      'Accept': 'application/json',
      'Accept-Language': localeProvider?.call() ?? 'en',
    };

    final token = tokenProvider();
    if (!anonymous && token != null) headers['Authorization'] = 'Bearer $token';

    // After the token: signing out must not empty it while this waits.
    if (deviceHeaders != null) {
      try {
        headers.addAll(await deviceHeaders!);
      } catch (_) {
        // Support loses a detail; the family's request still goes.
      }
    }

    http.Response response;

    try {
      final http.BaseRequest request;
      if (fields != null || files != null) {
        final form = http.MultipartRequest(method, uri)
          ..headers.addAll(headers);
        form.fields.addAll(fields ?? const {});
        for (final f in files ?? const <UploadFile>[]) {
          form.files.add(
            http.MultipartFile.fromBytes(
              f.field,
              f.bytes,
              filename: f.filename,
            ),
          );
        }
        request = form;
      } else {
        final plain = http.Request(method, uri)..headers.addAll(headers);
        if (body != null) {
          plain.headers['Content-Type'] = 'application/json';
          plain.body = jsonEncode(body);
        }
        request = plain;
      }

      // Uploads get longer: a few phone screenshots on a slow connection.
      final streamed = await _http
          .send(request)
          .timeout(files == null ? _timeout : _timeout * 4);
      response = await http.Response.fromStream(streamed);
    } on SocketException {
      throw _network(0);
    } on TimeoutException {
      throw _network(0);
    } on http.ClientException {
      throw _network(0);
    } on HandshakeException {
      throw _network(0);
    }

    Map<String, dynamic>? decoded;
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(utf8.decode(response.bodyBytes));
        if (raw is Map<String, dynamic>) decoded = raw;
      } catch (_) {
        decoded = null;
      }
    }

    final ok = response.statusCode >= 200 && response.statusCode < 300;

    if (ok) {
      // 204 No Content.
      return decoded ?? <String, dynamic>{'success': true, 'data': null};
    }

    // An expired or revoked token: drop it here rather than letting every
    // screen discover the problem separately.
    if (response.statusCode == 401) onUnauthenticated?.call();

    if (decoded != null && decoded['success'] == false) {
      final code = decoded['error_code'] as String? ?? 'SERVER_ERROR';

      // The app's feature list was out of date - re-read it in the background.
      if (code == 'FEATURE_LOCKED') onFeatureLocked?.call();

      // Today's free quiz is done: one popup, from here, for every screen.
      if (code == 'SUBSCRIPTION_REQUIRED') onSubscriptionRequired?.call();

      // Not an error to show: it opens the "Complete your profile" sheet.
      if (code == 'PROFILE_INCOMPLETE') {
        final missing = decoded['missing'];
        onProfileIncomplete?.call(
          missing is Map<String, dynamic> ? missing : null,
        );
      }

      final errors = <String, List<String>>{};
      final rawErrors = decoded['errors'];
      if (rawErrors is Map) {
        rawErrors.forEach((key, value) {
          if (value is List) errors['$key'] = value.map((e) => '$e').toList();
        });
      }

      throw ApiError(
        code,
        decoded['message'] as String? ?? 'Something went wrong.',
        response.statusCode,
        errors,
        decoded['feature'] as String?,
      );
    }

    throw _network(response.statusCode);
  }

  ApiError _network(int status) => ApiError(
    'NETWORK_ERROR',
    'We could not reach the server. Check your connection and try again.',
    status,
  );

  Uri _uri(String path, Query? query) {
    final base = AppConfig.apiBase.endsWith('/')
        ? AppConfig.apiBase
        : '${AppConfig.apiBase}/';
    final clean = path.startsWith('/') ? path.substring(1) : path;
    final uri = Uri.parse('$base$clean');

    if (query == null) return uri;

    // Drops empty values so `?district_id=` never reaches the server.
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value == null) return;
      final s = value is bool ? (value ? '1' : '0') : '$value';
      if (s.isEmpty) return;
      params[key] = s;
    });

    return uri.replace(queryParameters: {...uri.queryParameters, ...params});
  }
}
