import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether an update may ask, or restart the app, while [path] is open. Not
/// part-way through a quiz, a help desk message or a sign-up form: what has
/// been typed or answered there would be lost.
bool canInterruptForUpdate(String path) =>
    path != '/app/play' && !path.startsWith('/app/help/') && !path.startsWith('/auth/');

/// Keeps the app current without a trip to the Play Store.
///
/// When the app is opened it asks Google Play whether a newer version exists.
/// If so, Play shows its own "Update available" sheet; on a yes it downloads
/// while the child carries on. The finished download installs the next time
/// they leave the app, or at once from the "Restart" card ([ready]).
///
/// Android only, and only for a copy installed from Play: anywhere else the
/// check fails quietly and nothing is shown.
class AppUpdate extends ChangeNotifier with WidgetsBindingObserver {
  AppUpdate(this._prefs, {required this.canInterrupt});

  final SharedPreferences _prefs;

  /// See [canInterruptForUpdate].
  final bool Function() canInterrupt;

  static const _declinedAtKey = 'sq.update.declinedAt';
  static const _declinedVersionKey = 'sq.update.declinedVersion';

  /// How long a "no thanks" is respected before the same version is offered again.
  static const _askAgainAfter = Duration(days: 1);

  /// A new version is downloaded and only needs a restart.
  bool get ready => _ready;
  bool _ready = false;

  /// Play's own sheet may be about to open, or is open.
  bool get asking => _asking;
  bool _asking = false;

  bool _busy = false;

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void start() {
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    // After the first frame: Play draws its sheet over a running activity.
    WidgetsBinding.instance.addPostFrameCallback((_) => check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _asking = false; // Play's sheet is closed; a yes is still downloading.
      check();
    }
    // Out of sight, Play installs without covering the screen. Not from the
    // help desk: picking a screenshot also sends the app to the background.
    if (state == AppLifecycleState.paused && _ready && canInterrupt()) install();
  }

  Future<void> check() async {
    if (_busy || _ready) return;
    _busy = _asking = true;
    try {
      final info = await InAppUpdate.checkForUpdate();

      // Downloaded earlier, but the app was closed before it was installed.
      if (info.installStatus == InstallStatus.downloaded) return _markReady();

      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;

      final version = info.availableVersionCode ?? 0;
      if (_declinedRecently(version) || !canInterrupt()) return;

      // Resolves once the download is finished, not when they tap Update.
      final result = await InAppUpdate.startFlexibleUpdate();
      if (result == AppUpdateResult.success) {
        _markReady();
      } else if (result == AppUpdateResult.userDeniedUpdate) {
        await _prefs.setInt(_declinedVersionKey, version);
        await _prefs.setInt(_declinedAtKey, DateTime.now().millisecondsSinceEpoch);
      }
    } catch (_) {
      // No Play Store, no network, a failed download: the app works as it is,
      // and the next opening tries again.
    } finally {
      _busy = _asking = false;
    }
  }

  /// Installs the downloaded version. Play closes the app, and reopens it if
  /// it was on screen.
  void install() {
    if (!_ready) return;
    // Never awaited: the plugin does not answer this call.
    InAppUpdate.completeFlexibleUpdate().ignore();
  }

  bool _declinedRecently(int version) {
    if (_prefs.getInt(_declinedVersionKey) != version) return false;
    final at = DateTime.fromMillisecondsSinceEpoch(_prefs.getInt(_declinedAtKey) ?? 0);
    return DateTime.now().difference(at) < _askAgainAfter;
  }

  void _markReady() {
    _ready = true;
    notifyListeners();
  }
}
