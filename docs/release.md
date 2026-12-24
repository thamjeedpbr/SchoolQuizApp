# Releasing to Google Play

## Day to day

Merge to `main`, then tag:

```bash
git checkout main && git pull
git tag v1.0.1
git push origin v1.0.1
```

`.github/workflows/release-android.yml` then builds the signed App Bundle and
uploads it to Play. It refuses a tag that is not on `main`.

- **Version name** = the tag without `v` (`1.0.1`).
- **Version code** = `major*10000 + minor*100 + patch` (`v1.0.1` → `10001`).
  Every tag must therefore be higher than the last; minor and patch stay 0-99.
  The first, hand-uploaded build was `1.0.0` / code `1`.
- **What's new** text comes from `distribution/whatsnew/whatsnew-en-US`
  (max 500 characters) - edit it before tagging.
- **Tracks**: every release goes to **closed testing** (`alpha`) and
  **internal testing** - uploaded to closed testing, then copied to internal
  (Play refuses the same version code twice). Never to production.

Store listing text and graphics live in `fastlane/metadata/android/en-US/`.

## Promoting a release

Releases stop at the two testing tracks. To copy one to another track by hand,
nothing rebuilt:

```bash
gh workflow run promote-android.yml -f version=1.0.7 -f to=beta
```

or Actions → **Promote Android** → Run workflow. Inputs: `version`, `from`
(default `alpha`), `to` (default `internal`) and an optional `rollout`
fraction (`0.1` = a staged rollout to 10%).

`production` is only ever chosen on purpose. It needs production access on the
Play account (see *Personal developer accounts* below) and the service
account's *Release to production* permission; without either, Play refuses
and the run fails with its message.

## In-app updates

**Every release is compulsory.** The app asks Google Play in the background on a
fresh start and each time it comes back to the front (`lib/services/app_update.dart`).
When Play has a newer version, a sheet comes up with one button, **Update**, and no
way to close it (`lib/widgets/app/update_sheet.dart`).

- *Update* starts Play's own full-screen (immediate) update, or opens the Play Store
  page when that cannot start. Cancelled, failed or half-finished: the sheet is still there.
- **Only a clear answer from Play counts.** No internet, no answer within 10 seconds, a
  copy that did not come from Play, or an iPhone: the app opens as usual.
- It waits for the end of a quiz (the summary after five questions, or the finish line),
  a help desk message, a sign-up or password reset, and any other pop-up. It comes before
  the "Turn on notifications" sheet, never together with it.
- Malayalam or English follows the student's medium; English when signed out.

Nothing to do per release: whatever Play serves to that person's track is required. So a
release interrupts everybody on that track - do not send out several a day. Versions up to
1.0.30 do not have this: those families only get the older "Update available" offer.

It only works in a copy installed from Play. To try it, install one version that has this
sheet from the testing link, release a higher one, then reopen the app. Check that
cancelling, and leaving the app half-way through the download, both lead back to the sheet.

## One-time setup

### Upload key

The upload key is `~/hywill-upload.jks` (alias `upload`) on the release Mac; its
password is in `android/key.properties` (git-ignored). **Back both up somewhere
safe** (a password manager). Play App Signing holds the real app-signing key, so
a lost upload key can be reset through Play support - but that takes days.

### GitHub secrets (Settings → Secrets and variables → Actions)

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -i ~/hywill-upload.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
| `ANDROID_KEY_PASSWORD` | `keyPassword` from `android/key.properties` |
| `ANDROID_KEY_ALIAS` | `upload` |
| `PLAY_SERVICE_ACCOUNT_JSON` | the service-account JSON key (below) |

Optional variables: `API_BASE` (default
`https://quiz.quikpair.com/api/v1`), `SITE_URL` (default `https://hywill.in`).

### Play service account

1. Google Cloud console → create (or pick) a project → **IAM & Admin → Service
   accounts → Create**. No roles needed. Open it → **Keys → Add key → JSON**.
2. Enable the **Google Play Android Developer API** for that project.
3. Play Console → **Users and permissions → Invite new users** → the service
   account's email → app access **Hywill** → permissions *Release apps to testing
   tracks* and *Release to production…*, plus *View app information*.
4. Paste the JSON file's contents into `PLAY_SERVICE_ACCOUNT_JSON`.

The API cannot create the app or its first release: the first bundle is always
uploaded by hand in Play Console.

### hywill.in links

These open the app instead of the website (`AndroidManifest.xml`): the home page,
`/app` and the pages under it that have a screen here (quizzes, play,
leaderboards, journey, rewards, progress and so on), and WhatsApp's
`/auth/whatsapp` and `/auth/reset-password`. Each is listed by name.
**`/app/subscription`, `/about`, `/privacy` and `/delete-account` are left out on
purpose**: the app opens those on the site, and claiming one would loop.

Android hands links over only once it has verified
`https://hywill.in/.well-known/assetlinks.json`, which lives in
the website's repo. It needs the **App signing key certificate** SHA-256 from
Play Console → **App integrity** (not the upload key's); until that is in and
deployed, the links keep opening the website. Verification runs when the app is
installed or updated. To check it on a phone:

```bash
adb shell pm get-app-links com.hywill.learning
```

## Personal developer accounts

Play requires a closed test with at least 12 testers opted in for 14 days before
it grants production access to a personal account. Releases go to the
internal and closed testing tracks either way.
