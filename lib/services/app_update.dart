import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether a pop-up about the app itself may open over [path]. Not part-way
/// through a quiz, a help desk message, a sign-up or a password reset: an update
/// restarts the app, and what was answered or typed there would be lost.
bool canInterruptForUpdate(String path) =>
    path != '/app/play' && !path.startsWith('/app/help/') && (path == '/auth/login' || !path.startsWith('/auth/'));

/// Knows whether Google Play has a newer version, which the family then has to
/// install ([UpdatePrompt] shows the sheet).
///
/// Play is asked in the background on a fresh start, and each time the app comes
/// back to the front. Only a clear "there is a newer one" counts: no internet,
/// no answer, a copy that did not come from Play or a phone that is not Android
/// all leave the app open as usual.
class AppUpdate extends ChangeNotifier with WidgetsBindingObserver {
  /// How long Play gets to answer before the app carries on without it.
  static const answerWithin = Duration(seconds: 10);

  /// Play has a newer version than this one.
  bool get needed => _needed;
  bool _needed = false;

  /// Play is being asked, so [needed] may be about to change.
  bool get checking => _checking;
  bool _checking = false;

  /// Play's last answer. Good for starting one update only.
  AppUpdateInfo? _info;

  bool _away = false;
  bool _disposed = false;

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void start() {
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    // After the first frame, so that opening the app waits for nothing.
    WidgetsBinding.instance.addPostFrameCallback((_) => check());
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _away = true;
    } else if (state == AppLifecycleState.resumed && _away) {
      _away = false;
      check();
    }
  }

  Future<void> check() async {
    if (_checking) return;
    _checking = true;
    var needed = false;
    try {
      final info = _info = await InAppUpdate.checkForUpdate().timeout(answerWithin);
      needed = switch (info.updateAvailability) {
        UpdateAvailability.updateAvailable => true,
        // Started earlier and never finished.
        UpdateAvailability.developerTriggeredUpdateInProgress => true,
        _ => false,
      };
    } catch (_) {
      _info = null; // Not known, so not needed: never lock a child out.
    }
    if (_disposed) return;
    _checking = false;
    _needed = needed;
    notifyListeners();
  }

  /// Google Play's own full-screen update, or the app's page in the Play Store
  /// when that cannot start. A finished update closes the app; coming back from
  /// here means it was cancelled or did not work. Throws when neither opened.
  Future<void> update() async {
    try {
      final info = _info ?? await InAppUpdate.checkForUpdate().timeout(answerWithin);
      _info = null;
      if (info.immediateUpdateAllowed &&
          await InAppUpdate.performImmediateUpdate() != AppUpdateResult.inAppUpdateFailed) {
        return;
      }
    } catch (_) {
      // Play could not start it: its store page is the other way.
    }
    await _openStore();
  }

  static Future<void> _openStore() async {
    const id = 'com.hywill.learning';
    for (final page in ['market://details?id=$id', 'https://play.google.com/store/apps/details?id=$id']) {
      try {
        if (await launchUrl(Uri.parse(page), mode: LaunchMode.externalApplication)) return;
      } catch (_) {
        // No Play Store app on the phone: the browser next.
      }
    }
    throw StateError('The Play Store did not open');
  }
}
