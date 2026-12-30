# SyncMe

SyncMe is a Flutter app for groups on a trip. Members share their live location in a room, chat, drop map pins, and send SOS alerts. Android is the main target.

## How it works

- **The server decides.** Every change goes through a Postgres function in Supabase (`supabase/migrations`). The app never writes to rooms, members, positions, or messages directly. Only the server sends on the private realtime channel `room:<id>`.
- **Location sharing** runs in an Android foreground service (`lib/core/trip`). It continues when the user leaves the map and ends on Stop, leaving the room, sign-out, or the end of the trip.
- **Nothing is lost offline.** Route points, chat messages, and an SOS are saved on the phone first and repeated until the server confirms them.
- **Nearby phones** without internet exchange positions over Bluetooth and Wi-Fi (`lib/core/services/nearby_service.dart`). A room key proves membership.

```text
lib/
  core/trip/       location sharing: engine, background task, storage, server calls
  core/services/   push, links, connection, realtime channel, nearby phones
  features/        one folder per feature: bloc, repository, screens, widgets
supabase/
  migrations/      database, access rules, functions, scheduled jobs
  functions/       push notifications and account deletion
  tests/           database tests
```

## Set up the backend

The app needs this backend. An app from before the `launch_core` migration does not work with it, and the other way round.

1. Back up the database. In the Supabase dashboard, enable the `pg_cron` extension. It ends abandoned rooms and deletes routes after 90 days.
2. Check **Storage > Policies** for older policies on `avatars` and `group-avatars` that allow more than the ones in the migration.
3. Deploy the database and the functions:

   ```bash
   supabase link --project-ref <project-ref>
   supabase db push
   supabase functions deploy
   ```

4. Set the secrets `FCM_PROJECT_ID`, `FCM_SERVICE_ACCOUNT_EMAIL`, and `FCM_SERVICE_ACCOUNT_KEY` from a Firebase service account.
5. In **Realtime > Settings**, turn off public access, so that only private channels work.
6. In **Authentication > URL Configuration**, add `com.syncme.app://login-callback/`.

## Run the app

1. Put the Firebase file at `android/app/google-services.json`.
2. Add `MAPS_API_KEY=...` to `android/local.properties`. In Google Cloud, restrict the key to the app id `com.syncup.app` and your signing certificates.
3. Run:

   ```bash
   flutter pub get
   flutter run
   ```

The models use Freezed, and their generated files are in the repository. `build_runner` with the versions in `pubspec.yaml` hangs with Dart 3.14, so update the generator packages before you change a model.

## Test

```bash
flutter analyze
flutter test
supabase/tests/run.sh
```

The database tests need Docker and use a throwaway Postgres container.

## Release

1. Create a new upload key. Never use the old `syncup-release.keystore`, because its password was public.

   ```bash
   keytool -genkey -v -keystore android/upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `android/key.properties`. Both files are ignored by Git. Keep a backup.

   ```text
   storeFile=upload.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

3. Increase `version` in `pubspec.yaml` and run `flutter build appbundle`.
4. After the first upload, add the SHA-1 and SHA-256 of the Play signing key to Firebase and to the Maps key.

Play Console also needs the privacy policy and an account deletion page at public addresses, the data safety form, and the declaration for the location foreground service with a short video.

Links such as `https://syncup.app/join/room/ABC123` open the app only if you own the domain and host `/.well-known/assetlinks.json` there. The app shares `com.syncme.app://` links, which work without it.
