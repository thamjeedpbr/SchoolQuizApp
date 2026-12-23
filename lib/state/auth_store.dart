import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../services/phone_verification.dart';

const _tokenKey = 'sq.token';
const _studentKey = 'sq.student';
const _accountKey = 'sq.account';
const _signUpKey = 'sq.signup';

/// Where the journey map remembers the last stage it showed a child on.
String lastStageKey(int? studentId) => 'sq.stage.${studentId ?? 0}';

/// The signed-in account, and which child the app is currently acting as.
///
/// The rule from the backend: **the token carries the student**. Switching
/// child means asking for a new token bound to them, not setting a "current
/// student" flag the client could get wrong. So this store holds a token and a
/// mirror of who that token belongs to - never a student id sent with requests.
class AuthStore extends ChangeNotifier {
  AuthStore(this._prefs);

  final SharedPreferences _prefs;

  String? token;
  Account? account;
  Student? student;

  /// Bumped on every switch of child, so the shell can remount the screen and
  /// every panel refetches (the web app keys `<main>` on the student id).
  int generation = 0;

  Future<void>? _refreshing;

  bool get isSignedIn => token != null;
  List<Student> get students => account?.students ?? const [];
  bool get hasSeveralChildren => students.length > 1;

  /// The sign-up this phone started and has not finished: its number, and the
  /// reference that lets the server hand the typed details back to it alone.
  void rememberSignUp(String phone, String reference) =>
      unawaited(_prefs.setStringList(_signUpKey, [phone, reference]));
  void forgetSignUp() => unawaited(_prefs.remove(_signUpKey));
  String? signUpReference(String phone) {
    final kept = _prefs.getStringList(_signUpKey);
    return kept != null && kept.length == 2 && kept.first == phone ? kept.last : null;
  }

  /// Read whatever the last session left behind. Called once, at boot.
  void restore() {
    token = _prefs.getString(_tokenKey);
    student = _read(_studentKey, Student.fromJson);
    account = _read(_accountKey, Account.fromJson);
  }

  void trackRefresh(Future<void> pending) {
    _refreshing = pending.whenComplete(() => _refreshing = null);
  }

  /// Resolves once any in-flight refresh has landed or failed. Never throws.
  Future<void> settled() async {
    try {
      await _refreshing;
    } catch (_) {}
  }

  void setSession({required String token, required Account user, Student? student}) {
    this.token = token;
    account = user;
    this.student = student;
    generation++;
    _persist();
    notifyListeners();
  }

  /// After switching child: same account, new token, new student.
  void setStudent({required String token, required Student student}) {
    this.token = token;
    this.student = student;
    generation++;
    _persist();
    notifyListeners();
  }

  /// What a PROFILE_INCOMPLETE answer said is missing, applied at once so the
  /// "Complete your profile" sheet opens before `auth/me` is read again.
  void applyProfileMissing({List<String>? account, List<String>? student}) {
    final a = this.account;
    if (account != null && a != null) {
      this.account = Account.fromJson({...a.toJson(), 'profile_missing': account});
    }
    final s = this.student;
    if (student != null && s != null) {
      this.student = Student.fromJson({...s.toJson(), 'profile_missing': student});
    }
    _persist();
    notifyListeners();
  }

  void setAccount(Account next) {
    account = next;

    // Keep the acting student in step with the account payload, so a name or
    // class edited on the profile screen shows up in the header immediately.
    final current = student;
    if (current != null) {
      for (final s in next.students ?? const <Student>[]) {
        if (s.id == current.id) {
          student = s;
          break;
        }
      }
    }

    _persist();
    notifyListeners();
  }

  void clear() {
    if (token == null && account == null && student == null) return;
    token = null;
    account = null;
    student = null;
    _prefs.remove(_tokenKey);
    _prefs.remove(_studentKey);
    _prefs.remove(_accountKey);
    notifyListeners();
  }

  void _persist() {
    if (token != null) _prefs.setString(_tokenKey, token!);
    if (student != null) _prefs.setString(_studentKey, jsonEncode(student!.toJson()));
    if (account != null) _prefs.setString(_accountKey, jsonEncode(account!.toJson()));
  }

  T? _read<T>(String key, T Function(Map<String, dynamic>) f) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return f(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      _prefs.remove(key);
      return null;
    }
  }
}

/// Everything that changes who is signed in - the twin of `useAuth()`.
class AuthService {
  AuthService(this.api, this.store);

  final ApiClient api;
  final AuthStore store;

  /// Runs before the token is revoked, while it still works: this phone must
  /// stop getting the account's notifications. Set by the app; never throws.
  Future<void> Function()? onSigningOut;

  static String get _deviceName {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android app';
      case TargetPlatform.iOS:
        return 'iOS app';
      default:
        return 'Hywill app';
    }
  }

  void _setSessionFrom(dynamic data) {
    final m = asMap(data) ?? const {};
    store.setSession(
      token: asStr(m['token']) ?? '',
      user: Account.fromJson(asMap(m['user']) ?? const {}),
      student: asMap(m['student']) == null ? null : Student.fromJson(asMap(m['student'])!),
    );
  }

  Future<void> login(String login, String password) async {
    final data = await api.post(
      'auth/login',
      body: {'login': login, 'password': password, 'device_name': _deviceName},
      anonymous: true,
    );
    _setSessionFrom(data);
  }

  /// Spends a verified `login` phone verification: signed in, no password.
  Future<void> loginWithPhone(String reference) async {
    final data = await api.post(
      'auth/phone/login',
      body: {'reference': reference, 'device_name': _deviceName},
      anonymous: true,
    );
    _setSessionFrom(data);
  }

  Future<void> register(Map<String, dynamic> payload) async {
    final data = await api.post(
      'auth/register',
      body: {...payload, 'device_name': _deviceName},
      anonymous: true,
    );
    _setSessionFrom(data);
  }

  /// With phone verification on, sign-up is two calls: the form is saved here and
  /// becomes an account once the number is proven, even if the app is closed by
  /// then. [finishRegistration] signs this phone in to it.
  Future<PhoneVerificationStart> startRegistration(Map<String, dynamic> payload) async {
    final started = PhoneVerificationStart.fromJson(
      asMap(await api.post('auth/register/start', body: payload, anonymous: true)) ?? const {},
    );
    store.rememberSignUp('${payload['phone']}', started.reference);
    return started;
  }

  /// Is this number free? `registered`, `new`, or `pending` with the details of
  /// a sign-up this phone left unfinished (never its password).
  Future<({String status, Map<String, dynamic>? details})> checkRegistrationPhone(String phone) async {
    final data = asMap(
      await api.post(
        'auth/register/check',
        body: {'phone': phone, 'reference': store.signUpReference(phone)},
        anonymous: true,
      ),
    );
    return (status: asStr(data?['status']) ?? 'new', details: asMap(data?['details']));
  }

  Future<void> finishRegistration(String reference) async {
    final data = await api.post(
      'auth/register/finish',
      body: {'reference': reference, 'device_name': _deviceName},
      anonymous: true,
    );
    store.forgetSignUp();
    _setSessionFrom(data);
  }

  /// Always resolves. The local session is dropped whether or not the call lands.
  Future<void> logout() async {
    await onSigningOut?.call();
    try {
      await api.post('auth/logout');
    } catch (_) {
      // A dead token cannot be revoked, and the user still wants to be signed out.
    } finally {
      store.clear();
    }
  }

  /// Switching child = a new token bound to them. Never a "current student" flag.
  Future<Student> switchStudent(int studentId) async {
    final data = asMap(await api.post('students/$studentId/token')) ?? const {};
    final student = Student.fromJson(asMap(data['student']) ?? const {});
    store.setStudent(token: asStr(data['token']) ?? '', student: student);
    return student;
  }

  /// Re-reads the account, e.g. after adding or editing a child.
  Future<Account> refreshAccount() async {
    final account = Account.fromJson(asMap(await api.get('auth/me')) ?? const {});
    store.setAccount(account);
    return account;
  }

  /// Adds, changes or (with null) removes the account's email. Sign-up asks for
  /// a WhatsApp number only; an email is something a parent adds later. The
  /// current password is required, because an email can reset the password.
  Future<Account> updateEmail({required String? email, required String currentPassword}) async {
    final data = await api.patch('auth/me', body: {'email': email, 'current_password': currentPassword});
    final account = Account.fromJson(asMap(data) ?? const {});
    store.setAccount(account);
    return account;
  }

  /// Adds the WhatsApp number to an older account that has none. [verification]
  /// is a `register` proof when phone verification is switched on.
  Future<Account> updatePhone({required String phone, required String currentPassword, String? verification}) async {
    final data = await api.patch(
      'auth/me',
      body: {'phone': phone, 'current_password': currentPassword, 'phone_verification': verification},
    );
    final account = Account.fromJson(asMap(data) ?? const {});
    store.setAccount(account);
    return account;
  }

  /// `delivery`: `sent` | `not_registered` | `not_on_whatsapp`. With the admin's
  /// WhatsApp verification on, `verification` is set instead of a code being
  /// sent: the family messages us, then sets the password with its reference.
  Future<({String delivery, PhoneVerificationStart? verification})> requestPasswordReset(String login) async {
    final data = asMap(await api.post('auth/forgot-password', body: {'login': login}, anonymous: true));
    final whatsapp = data != null && data['method'] == 'whatsapp' && (asStr(data['reference']) ?? '').isNotEmpty;

    return (
      delivery: asStr(data?['delivery']) ?? 'sent',
      verification: whatsapp ? PhoneVerificationStart.fromJson(data) : null,
    );
  }

  /// [code] is the typed one; after verifying in WhatsApp pass [verification].
  Future<void> resetPassword({
    required String login,
    String? code,
    String? verification,
    required String password,
    required String passwordConfirmation,
  }) async {
    final data = await api.post(
      'auth/reset-password',
      body: {
        'login': login,
        'code': ?code,
        'verification': ?verification,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
      anonymous: true,
    );
    _setSessionFrom(data);
  }
}
