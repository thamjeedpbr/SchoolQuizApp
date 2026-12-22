# Push notifications (Android)

Through Firebase Cloud Messaging. The backend half is
`../schoolQuiz/docs/push-notifications.md`; the website's twin is
`../schoolQuiz-Frontend/docs/push-notifications.md`.

## Turning it on

1. Firebase console → Project settings → **Add app → Android**, package name
   `com.hywill.learning`. Use the same project as the website.
2. Download `google-services.json` into `android/app/` and **commit it**: the release
   workflow builds from the repo. It holds public identifiers, not a secret.
3. Admin panel → System → Push notifications: upload that project's
   **service-account key**. That one is secret and never belongs in this repo.
4. Play Console → **App content → Data safety**: check that the answers cover the
   device identifier push uses, before releasing.

Without `google-services.json` the app builds and runs as usual, and push is not
offered anywhere.

## How it fits together

| | |
|---|---|
| `lib/services/push_client.dart` | The only code that touches Firebase, behind an interface for the tests. |
| `lib/services/push_service.dart` | On, off, registering with `POST /devices`, and what a push or a tap does. |
| `lib/widgets/app/push_card.dart` | The invitation (home, inbox) and the on/off control (profile). |
| `MainActivity.kt` | The notification channel, and opening the phone's settings. |

- **Android 13+ asks for permission**, only after a tap on our own card. Once refused,
  the profile card leads to the phone's settings.
- **App closed or in the background:** Android shows the notification; a tap opens the
  inbox. **App open:** a short message with *Open*, and the bell and inbox refresh. Not
  during a question, a help-desk message or sign-up.
- **Signing out** removes the device from the account, and so does a session that ends
  by itself.
- The device is registered by **token**, which the plugin marks deprecated. Its
  replacement switches tokens off, and the backend sends to tokens - change both together.
- **iOS** is skipped until it has an APNs key: see `FirebasePushClient.init`.

## Trying it

A real phone, or an emulator image with Google Play. Turn it on in Profile, then send an
announcement to your own account from the admin panel. Try it with the app open, in the
background, and swiped away.
