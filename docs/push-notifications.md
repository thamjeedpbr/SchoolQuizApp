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
| `lib/services/notification_target.dart` | Which screen each destination key means, and opening it. |
| `HywillMessagingService.kt` | Adds the logo in colour to what Firebase shows. |
| `lib/widgets/app/push_card.dart` | The invitation (home, inbox) and the on/off control (profile). |
| `lib/widgets/app/push_prompt.dart` | The question on the home screen after log-in, asked again a week later. |
| `MainActivity.kt` | The notification channel, and opening the phone's settings. |

- **Android 13+ asks for permission**, only after **Turn on** in our own question or card. Our question
  comes after the welcome guide and a complete profile, and not to a family that has
  already chosen. If notifications are still off a week later it comes **once more**, then
  never again on that phone. "Not now" on the card holds it back for the card's 30 days. Allowing notifications in the phone's settings alone is not
  enough: *Turn on* is what registers the device. Once refused,
  the profile card leads to the phone's settings.
- **App closed or in the background:** Android shows the notification; a tap opens
  what it is about. **App open:** a short message with *Open*, and the bell and inbox refresh. Not
  during a question, a help-desk message or sign-up.
- **Where a tap goes** is a key in the message (`daily_quiz`, `question_group` + id), never
  an address. A key this version does not know opens the inbox. A row in the inbox opens
  the same way.
- **About another child on the account?** It switches to them first and says "Now
  answering as …". If that fails it opens the inbox, never a quiz under the wrong name.
- **The logo.** Android paints the small icon (`ic_notification`) in one colour, whatever
  it is given. The logo in colour is the *large* icon, which Firebase cannot set: once it
  has shown a notification, `HywillMessagingService` shows the same one again with the logo
  on it. Phone makers choose where it goes; if it fails, the plain one stays.
- **Signing out** removes the device from the account, and so does a session that ends
  by itself.
- The device is registered by **token**, which the plugin marks deprecated. Its
  replacement switches tokens off, and the backend sends to tokens - change both together.
- **iOS** is skipped until it has an APNs key: see `FirebasePushClient.init`.

## Trying it

A real phone, or an emulator image with Google Play. Turn it on in Profile, then send an
announcement to your own account from the admin panel. Try it with the app open, in the
background, and swiped away.
