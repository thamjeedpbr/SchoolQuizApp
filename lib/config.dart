/// Build-time configuration. Every value can be overridden with `--dart-define`:
///
///   flutter run --dart-define=API_BASE=http://192.168.1.34:8000/api/v1
///   flutter build appbundle --dart-define=API_BASE=https://api.hywill.in/api/v1
///
/// The defaults point at the Laravel backend as Herd serves it locally.
abstract final class AppConfig {
  /// The Laravel backend's `/api/v1`.
  static const apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'http://schoolquiz.test/api/v1',
  );

  /// The public website - shared in "Tell a friend", and where About opens.
  static const siteUrl = String.fromEnvironment(
    'SITE_URL',
    defaultValue: 'https://hywill.in',
  );

  static const siteName = 'Hywill';

  /// The pause between tapping an answer and it being sent. 0 = on the tap,
  /// exactly as the web app ships (`NUXT_PUBLIC_AUTO_SUBMIT_MS`).
  static const autoSubmitMs = int.fromEnvironment('AUTO_SUBMIT_MS', defaultValue: 0);

  /// Whether the Android app takes payment itself: Razorpay's native checkout
  /// opens on the plans screen and the app confirms the payment with the server.
  /// On by default. Build with `--dart-define=IN_APP_CHECKOUT=false` to send
  /// Android families to the website to buy instead. iOS never takes payment in
  /// the app (Apple requires its own billing for digital subscriptions), and
  /// the web build has the website's own checkout.
  static const inAppCheckout = bool.fromEnvironment('IN_APP_CHECKOUT', defaultValue: true);
}
