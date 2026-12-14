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
- **Track**: the repository variable `PLAY_TRACK` (default `alpha` = closed
  testing). Set it to `production` once Play has granted production access.

Store listing text and graphics live in `fastlane/metadata/android/en-US/`.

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

Optional variables: `PLAY_TRACK`, `API_BASE` (default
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

## Personal developer accounts

Play requires a closed test with at least 12 testers opted in for 14 days before
it grants production access to a personal account. Until then, releases go to
the closed testing (`alpha`) track.
