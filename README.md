# Hywill — Flutter app

The student app for **Hywill Learning** (Kerala LSS / USS / CM Kids scholarship
practice), for the Play Store and the App Store. It is a screen-for-screen port of
the signed-in part of the Nuxt web app (`../schoolQuiz-Frontend`, `/app/**` and
`/auth/**`) and talks to the same Laravel API (`../schoolQuiz`, `/api/v1`).

There is no public website inside the app: it opens on the log-in screen, or
straight on the home screen when a session is saved.

## Layout

```
lib/
  main.dart            boot: restore the session, re-read the account, providers
  config.dart          build-time settings (--dart-define)
  router.dart          go_router: auth guard, plan-feature locks, every route
  api/api_client.dart  the one door to the backend (envelope, token, 401, error_code)
  models/models.dart   the API contract (mirrors the web app's shared/types/api.ts)
  state/auth_store.dart  token + account + acting child; AuthService (login, switch child…)
  services/            Catalog, Features, PlayModes/QuizTypes, Sound, push notifications, the device headers
  theme/tokens.dart    design tokens - the web app's main.css @theme, one for one
  widgets/ui/          the Ui* kit (UiButton, UiCard, UiSelect…)
  widgets/app/         shell: bottom nav, drifting backdrop, page headers, footer
  widgets/shared.dart  SubjectMark, StudentSwitcher, QuizGroupContent…
  screens/             one folder per web page
```

The design rules of `../schoolQuiz-Frontend/docs/design-system.md` apply here
unchanged: tokens only, purple is what the app *is*, pink is what it wants you to
*do*, yellow is reward, green/red only for answer feedback.

## Run

```bash
flutter pub get
flutter run                                   # API at http://schoolquiz.test/api/v1 (Herd)
flutter run --dart-define=API_BASE=http://192.168.1.34:8000/api/v1   # a real phone on the LAN
```

The Android emulator cannot resolve `schoolquiz.test`; use
`--dart-define=API_BASE=http://10.0.2.2:8000/api/v1` with `php artisan serve`.

| `--dart-define` | Default | |
|---|---|---|
| `API_BASE` | `http://schoolquiz.test/api/v1` | The Laravel API. **Must be https in release.** |
| `SITE_URL` | `https://hywill.in` | Shared in "Tell a friend"; where plans are bought |
| `AUTO_SUBMIT_MS` | `0` | Pause before a one-tap answer is sent |
| `IN_APP_CHECKOUT` | `false` | See *Payments* below |

## Screenshots

An administrator picks which screens block screenshots and screen recording (admin
panel: System → Settings → *Screenshots in the app*; only the questions by default).
`lib/services/screenshot_guard.dart` reads the list from `GET /app-config`, maps each
route to a screen key, and tells `MainActivity` / `AppDelegate` to block or allow. A
new route needs a key in `screenKey()`, or it can always be captured.

## Release

App id / bundle id: **`com.hywill.learning`** (change in
`android/app/build.gradle.kts` and the Xcode project before the first upload if
you want another).

Version: `version:` in `pubspec.yaml` (`1.0.0+1` = name + build number).

### Android (Play Store)

1. Create an upload key once:
   ```bash
   keytool -genkey -v -keystore ~/hywill-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties` (git-ignored):
   ```
   storePassword=…
   keyPassword=…
   keyAlias=upload
   storeFile=/Users/you/hywill-upload.jks
   ```
3. Build the bundle and upload it in Play Console:
   ```bash
   flutter build appbundle --release --dart-define=API_BASE=https://YOUR-API/api/v1
   ```

### iOS (App Store)

1. Open `ios/Runner.xcworkspace` in Xcode → Runner → Signing & Capabilities →
   choose the team.
2. ```bash
   flutter build ipa --release --dart-define=API_BASE=https://YOUR-API/api/v1
   ```
3. Upload `build/ios/ipa/*.ipa` with Transporter or Xcode Organizer.

### Icons and splash

Generated from `assets/images/` with `dart run flutter_launcher_icons` and
`dart run flutter_native_splash:create` (settings at the end of `pubspec.yaml`).
The source icon is the web app's 512 px PWA icon — supply a 1024 px master before
App Store submission.

## Payments

The web app takes payment with Razorpay. Apple and Google both require their own
in-app billing for digital subscriptions sold inside an app, so the store builds
do not take money: the plans screen shows the family's standing and the plans,
and on Android sends them to the website to buy; on iOS it shows no purchase link
at all (App Store guideline 3.1.1). A plan bought on the website shows up in the
app on its next start, because the account is re-read every launch.

## Not in the app (on purpose)

- The public marketing site and the free taster (`/`, `/about`).
- The PWA install prompt and the desktop sidebar.
- Push on iOS. Android has it - see
  [`docs/push-notifications.md`](docs/push-notifications.md).
