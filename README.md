# SYNQ

SYNQ is a Flutter web and Android application for collaborative academic learning. It includes dashboards, quizzes, discussions, study materials, QR-only friend connections, progress tracking, leaderboard data, and notifications.

## Technology

- Flutter 3.41.9
- Dart 3.11.5
- Provider state management
- Express/MySQL repository architecture
- Local demo mode
- Material 3
- Inter via Google Fonts

## Run locally

```powershell
cd C:\SYNQ
flutter pub get
flutter run -d chrome --web-port=8080
```

Open `http://localhost:8080`.

The app starts in clearly marked demo mode and includes realistic sample records. It does not present demo data as real student data.

To connect the web app to a separate Express backend, build or run it with an environment-based API definition:

```powershell
flutter run -d chrome --web-port=5191 --dart-define=SYNQ_API_URL=http://localhost:3000
flutter build web --release --dart-define=SYNQ_API_URL=https://api.example.com
```

## Android

```powershell
flutter devices
flutter run -d <android-device-id>
flutter build apk --release
```

The release APK is written to `build\app\outputs\flutter-apk\app-release.apk`.

## Project structure

- `lib/theme` - centralized SYNQ design tokens
- `lib/widgets` - responsive app shell and navigation
- `lib/screens` - dashboard and system modules
- `lib/models` - demo models
- `lib/state` - application state
- `backend` - Express API, authentication, uploads, MySQL migrations
- `supabase/migrations` - legacy Supabase migration retained for reference
- `docs` - setup and implementation documentation

## Aiven MySQL

Live credentials are not stored in source. Follow [docs/DATABASE_SETUP.md](docs/DATABASE_SETUP.md) to configure the dedicated SYNQ account and CA certificate for Aiven `defaultdb`.
