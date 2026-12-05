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

  /// Whether the app may take payment itself (Razorpay checkout on the plans
  /// screen). Off by default: Apple and Google both require their own billing
  /// for digital subscriptions sold inside an app, so the store builds show
  /// the plans and send the family to the website to buy instead.
  static const inAppCheckout = bool.fromEnvironment('IN_APP_CHECKOUT', defaultValue: false);
}
