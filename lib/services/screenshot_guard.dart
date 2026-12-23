import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';

/// The backend's name for the screen at [path] - its `Enums\AppScreen`. Null for
/// a page that has none, which is never blocked.
String? screenKey(String path) {
  bool under(String base) => path == base || path.startsWith('$base/');

  return switch (path) {
    '/app' => 'home',
    '/app/play' => 'questions',
    _ when under('/app/quizzes') || under('/app/practice') || under('/app/timed') => 'quizzes',
    _ when under('/app/journey') => 'journey',
    _ when under('/app/leaderboards') => 'leaderboards',
    _ when under('/app/progress') => 'progress',
    _ when under('/app/rewards') => 'rewards',
    _ when under('/app/profile') => 'profile',
    _ when under('/app/subscription') => 'subscription',
    _ when under('/app/help') => 'help_desk',
    _ when under('/app/notifications') => 'notifications',
    _ when under('/app/tutorial') => 'tutorial',
    _ when under('/auth/register') => 'registration',
    _ when under('/auth') => 'login',
    _ => null,
  };
}

/// Blocks screenshots and screen recording on the screens an administrator
/// picked (admin panel: System -> Settings), and allows them on the rest.
///
/// The list comes from `GET app-config` when the app is opened or returned to,
/// and is remembered, so a phone that is offline keeps the last one. The phone
/// starts blocked (MainActivity, AppDelegate) until the first screen is known.
class ScreenshotGuard with WidgetsBindingObserver {
  ScreenshotGuard(this._prefs, this._api, this._router);

  final SharedPreferences _prefs;
  final ApiClient _api;
  final GoRouter _router;

  static const _channel = MethodChannel('hywill/screenshots');
  static const _blockedKey = 'sq.screenshots.blocked';
  static const _refreshEvery = Duration(minutes: 1);

  /// Longer than a page takes to slide away: a question must not be capturable
  /// while it is still partly on screen.
  static const allowAfter = Duration(milliseconds: 600);

  /// Until the server has answered once: the questions.
  late Set<String> _blocked = (_prefs.getStringList(_blockedKey) ?? const ['questions']).toSet();

  /// What the phone was last told. It starts out blocking.
  bool _blocking = true;
  Timer? _allow;
  DateTime? _readAt;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _router.routerDelegate.addListener(_apply);
    _apply();
    refresh().ignore();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.routerDelegate.removeListener(_apply);
    _allow?.cancel();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final readAt = _readAt;
    if (readAt != null && DateTime.now().difference(readAt) < _refreshEvery) return;
    refresh().ignore();
  }

  Future<void> refresh() async {
    _readAt = DateTime.now();
    final Object? data;
    try {
      data = await _api.get('app-config', anonymous: true);
    } on ApiError {
      return; // Offline, or an older server: keep the list we have.
    }

    final screenshots = data is Map ? data['screenshots'] : null;
    final blocked = screenshots is Map ? screenshots['blocked'] : null;
    if (blocked is! List) return;

    _blocked = blocked.map((e) => '$e').toSet();
    _apply();
    await _prefs.setStringList(_blockedKey, _blocked.toList());
  }

  void _apply() {
    // Before the first page is worked out, stay as the phone started: blocked.
    if (_router.routerDelegate.currentConfiguration.isEmpty) return;

    if (_blocked.contains(screenKey(_router.state.uri.path))) {
      _allow?.cancel();
      _allow = null;
      _tell(true);
    } else if (_blocking) {
      _allow ??= Timer(allowAfter, () {
        _allow = null;
        _tell(false);
      });
    }
  }

  void _tell(bool block) {
    if (_blocking == block) return;
    _blocking = block;
    // No such channel in a browser, which cannot block screenshots at all.
    _channel.invokeMethod<void>('setBlocked', block).then((_) {}, onError: (_) {});
  }
}
