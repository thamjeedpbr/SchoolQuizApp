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
| `lib/services/push_service.dart` | Asking, registering with `POST /devices`, and what a push or a tap does. |
| `lib/services/notification_target.dart` | Which screen each destination key means, and opening it. |
| `HywillMessagingService.kt` | Shows a push while the app is open, and adds the logo in colour to what Firebase shows. |
| `lib/widgets/app/push_card.dart` | "Notifications are off": the way back on (home, inbox, profile). |
| `lib/widgets/app/push_sheet.dart` | "Turn on notifications": the sheet on opening the app with them off. |
| `MainActivity.kt` | The notification channel, and opening the phone's settings. |

- **On by itself.** Android 13+ asks for permission the first time the app opens, before
  sign-in, and once more a week after a refusal; Android itself stays silent after two.
  Older Android allows it without asking. A phone that allows it is registered as soon as
  somebody is signed in, and on every launch.
- **There is no switch in the app.** Notifications are turned off in the phone's settings; on
  the next launch the app then removes the device from the server. While they are off, a card
  leads back: *Open settings*, hidden for 30 days by "Not now" except in the profile. Once they
  are on, the profile says so and offers nothing.
- **A sheet each time the app is opened with them off**, signed in only: on a fresh start, or
  coming back after 30 minutes. Once per opening; it waits for a clear screen, never over a
  question, a form or another pop-up, and a compulsory update (`docs/release.md`) comes first. *Turn on* asks Android, or opens the phone's settings
  when Android will not ask. An opening where Android put its own question gets no sheet.
- A family that used the old *Turn off* stays off until they tap *Turn on*.
- **Always in the phone's notification bar**, never as a message inside the app. App closed or
  in the background: Firebase shows it. App open: Firebase does not, so
  `HywillMessagingService` does, looking the same; the bell and the inbox refresh too. A tap
  opens what it is about.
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

A real phone, or an emulator image with Google Play. Allow notifications, then send an
announcement to your own account from the admin panel. Try it with the app open, in the
background, and swiped away.
