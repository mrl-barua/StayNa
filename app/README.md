# StayNa — Flutter app

Owner + tenant mobile app for the StayNa boarding-house management platform (single app; the JWT role routes to the owner or tenant shell). Package name stays `boarding_house` (internal, intentional).

## Running (dev)

Toolchain: Flutter 3.44.0 (CI-pinned in `.github/workflows/ci.yml` — keep local in sync).

Do **not** use Android emulators on the dev laptop (they crash it). Use a USB-attached device:

```sh
adb devices
adb reverse tcp:3001 tcp:3001
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001
```

The default `API_BASE_URL` (`http://10.0.2.2:3001`) only works on emulators.

## Checks

```sh
flutter analyze
flutter test
```

## Release signing (Android)

Release builds read `android/key.properties` (git-ignored). Without it, release builds fall
back to **debug signing** with a build warning — fine for local `flutter run --release`,
never distributable.

One-time setup:

```sh
keytool -genkey -v -keystore %USERPROFILE%\stayna-release.jks ^
  -keyalg RSA -keysize 2048 -validity 10000 -alias stayna
```

Then create `android/key.properties`:

```properties
storeFile=C:/Users/<you>/stayna-release.jks
storePassword=<store password>
keyAlias=stayna
keyPassword=<key password>
```

Keep the keystore + passwords backed up somewhere safe and private — losing them means
losing the ability to update the app on the Play Store. Never commit either file
(`android/.gitignore` already covers `key.properties`, `*.jks`, `*.keystore`).

Build: `flutter build apk --release --dart-define=API_BASE_URL=https://<prod-api-host>`
(or `appbundle` for Play).

Once this keystore exists, base64-encode it and add it (plus the three passwords/alias) as repo
secrets so `.github/workflows/play-internal.yml` can produce versioned, release-signed Play
internal-track builds automatically — see `docs/PLAY-STORE.md` §1 for the exact secret names and
what the workflow does.
