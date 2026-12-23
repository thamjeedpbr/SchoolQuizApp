import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'notification_target.dart';

/// The phone's side of push notifications. An interface so [PushService] can be
/// tested without Firebase.
abstract interface class PushClient {
  /// False when this build cannot push: not Android, or no google-services.json.
  Future<bool> init();

  Future<bool> isAllowed();

  /// Android 13+ shows its own question; before that the answer is always yes.
  Future<bool> askPermission();

  Future<String?> getToken();
  Future<void> deleteToken();
  Future<void> openSettings();

  Stream<String> get onToken;

  /// A push arrived with the app on screen. `HywillMessagingService` puts it in
  /// the notification bar, as Android does when the app is closed.
  Stream<void> get onForeground;

  /// A tapped notification, with the app running.
  Stream<NotificationTarget> get onTap;

  /// The tapped notification that started the app, if one did. Given once.
  Future<NotificationTarget?> openedByTap();
}

/// Firebase Cloud Messaging. Android only until the iOS app has an APNs key.
///
/// By token, although the plugin now prefers register() and installation IDs:
/// that switches tokens off, and the backend sends to tokens.
class FirebasePushClient implements PushClient {
  static const _channel = MethodChannel('hywill/notifications');

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  @override
  Future<bool> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      await Firebase.initializeApp();
      return true;
    } catch (_) {
      // Built without android/app/google-services.json.
      return false;
    }
  }

  static bool _allowed(NotificationSettings s) => s.authorizationStatus == AuthorizationStatus.authorized;

  @override
  Future<bool> isAllowed() async => _allowed(await _fcm.getNotificationSettings());

  @override
  Future<bool> askPermission() async => _allowed(await _fcm.requestPermission());

  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => _fcm.getToken();

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _fcm.deleteToken();

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');

  @override
  // ignore: deprecated_member_use
  Stream<String> get onToken => _fcm.onTokenRefresh;

  @override
  Stream<void> get onForeground => FirebaseMessaging.onMessage;

  @override
  Stream<NotificationTarget> get onTap =>
      FirebaseMessaging.onMessageOpenedApp.map((m) => NotificationTarget.fromPush(m.data));

  @override
  Future<NotificationTarget?> openedByTap() async {
    final message = await _fcm.getInitialMessage();
    return message == null ? null : NotificationTarget.fromPush(message.data);
  }
}
