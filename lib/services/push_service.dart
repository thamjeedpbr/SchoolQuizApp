import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../state/auth_store.dart';
import 'notification_target.dart';
import 'push_client.dart';

enum PushStatus {
  /// This build or phone cannot push: show nothing.
  unavailable,

  /// Refused; the phone's settings can undo that.
  blocked,

  /// Not answered yet, or turned off in the app when that was possible.
  off,
  on,
}

/// Push notifications on this phone (the web app's `usePush`).
///
/// On by itself: Android's permission is asked for the first time the app opens,
/// and a phone that allows it is registered as soon as somebody is signed in.
/// Only the phone's own settings turn it off.
///
/// Firebase hands out a token and the backend (`POST /devices`) sends to it. The
/// device belongs to the ACCOUNT, so switching child changes nothing here. Every
/// notification is shown in the phone's notification bar, app open or closed, and
/// never inside the app; [received] refreshes the bell and the inbox.
class PushService extends ChangeNotifier {
  PushService(this._prefs, this._api, this._auth, this._client);

  final SharedPreferences _prefs;
  final ApiClient _api;
  final AuthStore _auth;
  final PushClient _client;

  /// 'on' while this phone is registered. 'off' was the family's own choice, in
  /// a version that had a switch: it stands until they tap "Turn on".
  static const choiceKey = 'sq.push';

  /// Whether the permission question has been answered "no" here.
  static const refusedKey = 'sq.push.refused';

  /// When to ask the second and last time (epoch milliseconds); 0 once done.
  static const askAgainKey = 'sq.push.askAt';
  static const _askAgainAfter = Duration(days: 7);

  /// Signing out must not hang on a dead connection.
  static const _unregisterWait = Duration(seconds: 3);

  PushStatus get status => _status;
  PushStatus _status = PushStatus.unavailable;

  /// The launch is past its question, if there was one: [status] can be trusted.
  bool get launched => _launched;
  bool _launched = false;

  /// This launch put Android's own question to the family.
  bool get askedByAndroid => _askedByAndroid;
  bool _askedByAndroid = false;

  /// Ticks when there may be something new in the inbox.
  final ValueNotifier<int> received = ValueNotifier(0);

  /// Set by the app: goes where a tapped notification leads.
  void Function(NotificationTarget target)? open;

  bool _ready = false;
  bool _wasSignedIn = false;
  bool _disposed = false;
  String? _token;
  final List<StreamSubscription<void>> _subs = [];

  /// Token work runs one at a time: a sign-in straight after a sign-out must not
  /// have its new token deleted by the sign-out's clean-up.
  Future<void> _queue = Future.value();

  Future<void> start() async {
    if (!await _client.init() || _disposed) {
      _launched = true;
      return;
    }
    _ready = true;

    _subs.addAll([
      _client.onToken.listen((token) {
        if (_status == PushStatus.on && _auth.isSignedIn && token != _token) _send(token).ignore();
      }),
      _client.onForeground.listen((_) {
        if (_auth.isSignedIn) received.value++;
      }),
      _client.onTap.listen(tapped),
    ]);

    _wasSignedIn = _auth.isSignedIn;
    _auth.addListener(_authChanged);

    // A failure is retried on the next launch; nothing on screen waits on it.
    _askThenSync().ignore();
    final launch = await _client.openedByTap();
    if (launch != null) tapped(launch);
  }

  /// A notification was tapped.
  void tapped(NotificationTarget target) {
    if (!_auth.isSignedIn || _disposed) return;
    received.value++;
    _markRead(target.notificationId).ignore();
    open?.call(target);
  }

  Future<void> _markRead(String? id) async {
    if (id == null) return;
    await _api.post('notifications/${Uri.encodeComponent(id)}/read');
    if (!_disposed) received.value++;
  }

  void _authChanged() {
    if (_auth.isSignedIn == _wasSignedIn) return;
    _wasSignedIn = _auth.isSignedIn;
    if (_wasSignedIn) {
      _sync().ignore();
    } else {
      // However the session ended - a 401 too - the next person to hold this
      // phone must not see this family's notifications.
      _dropToken().ignore();
    }
  }

  /// The app came back to the front: the permission may have been changed in
  /// the phone's settings, and pushes that landed meanwhile were not heard here.
  Future<void> resumed() async {
    if (!_ready) return;
    await _sync();
    if (_status == PushStatus.on && _auth.isSignedIn) received.value++;
  }

  /// Android's own question, the first time the app opens and once more a week
  /// after a refusal. Android itself stays silent after two refusals.
  Future<void> _askThenSync() async {
    try {
      await _refreshStatus();
      if (_status != PushStatus.on && _prefs.getString(choiceKey) != 'off' && _isTimeToAsk()) {
        _askedByAndroid = true;
        final first = _prefs.getInt(askAgainKey) == null;
        await _prefs.setInt(askAgainKey, first ? DateTime.now().add(_askAgainAfter).millisecondsSinceEpoch : 0);
        if (!await _client.askPermission()) await _prefs.setBool(refusedKey, true);
      }
    } finally {
      _launched = true;
    }
    await _sync();
  }

  bool _isTimeToAsk() {
    final at = _prefs.getInt(askAgainKey);
    return at == null || (at != 0 && DateTime.now().millisecondsSinceEpoch >= at);
  }

  /// On every launch and sign-in: tokens rotate, and phones change hands.
  Future<void> _sync() async {
    await _refreshStatus();
    if (_status == PushStatus.on) {
      if (_auth.isSignedIn) await _register();
    } else if (_prefs.getString(choiceKey) == 'on') {
      // Turned off in the phone's settings since: the server forgets this phone.
      if (_auth.isSignedIn) _token ??= await _client.getToken();
      await unregister();
      await _dropToken();
    }
  }

  Future<void> _refreshStatus() async {
    final allowed = await _client.isAllowed();
    if (allowed) {
      await _prefs.remove(refusedKey);
      _setStatus(_prefs.getString(choiceKey) == 'off' ? PushStatus.off : PushStatus.on);
    } else {
      _setStatus(_prefs.getBool(refusedKey) == true ? PushStatus.blocked : PushStatus.off);
    }
  }

  void _setStatus(PushStatus next) {
    if (_disposed || next == _status) return;
    _status = next;
    notifyListeners();
  }

  /// Turn on, from a tap. Throws when the phone could not be registered.
  Future<void> enable() async {
    if (await _client.askPermission()) {
      await _register();
      if (_prefs.getString(choiceKey) == 'off') await _prefs.remove(choiceKey);
    } else {
      await _prefs.setBool(refusedKey, true);
    }
    await _refreshStatus();
  }

  /// To allow them there. Going is a yes, so an old "off" no longer stands in
  /// the way once they come back with it allowed.
  Future<void> openSettings() async {
    if (_prefs.getString(choiceKey) == 'off') await _prefs.remove(choiceKey);
    await _client.openSettings();
  }

  Future<void> _register() => _serial(() async {
    final token = await _client.getToken();
    if (token == null) throw StateError('Firebase gave no token.');
    // Already sent since this launch or sign-in.
    if (_auth.isSignedIn && token != _token) await _send(token);
  });

  Future<void> _send(String token) async {
    await _api.post('devices', body: {'token': token, 'platform': 'android'});
    _token = token;
    await _prefs.setString(choiceKey, 'on');
  }

  /// Before signing out, while the account's token still works. Never throws.
  Future<void> unregister() async {
    final token = _token;
    if (token == null) return;
    _token = null;
    try {
      await _api.del('devices', body: {'token': token}).timeout(_unregisterWait);
    } catch (_) {
      // Dropping the token does the job from the other end.
    }
  }

  Future<void> _dropToken() => _serial(() async {
    _token = null;
    if (_prefs.getString(choiceKey) == 'on') await _prefs.remove(choiceKey);
    try {
      await _client.deleteToken();
    } catch (_) {
      // Offline, or there was none.
    }
  });

  Future<void> _serial(Future<void> Function() work) {
    final run = _queue.then((_) => work());
    _queue = run.catchError((_) {});
    return run;
  }

  @override
  void dispose() {
    _disposed = true;
    _auth.removeListener(_authChanged);
    for (final s in _subs) {
      s.cancel();
    }
    received.dispose();
    super.dispose();
  }
}
